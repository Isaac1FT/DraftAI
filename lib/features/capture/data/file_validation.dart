import 'dart:convert';
import 'dart:typed_data';

import '../../notes/domain/entities.dart';

abstract final class FileValidation {
  static const maxBytes = 15 * 1024 * 1024;
  static const _pngHeader = [137, 80, 78, 71, 13, 10, 26, 10];
  static const _jpegHeader = [255, 216, 255];

  static String? imageMime(Uint8List bytes) {
    if (_hasPrefix(bytes, _pngHeader)) return 'image/png';
    if (_hasPrefix(bytes, _jpegHeader)) return 'image/jpeg';
    if (_isWebp(bytes)) return 'image/webp';
    return null;
  }

  static bool _hasPrefix(Uint8List bytes, List<int> prefix) {
    if (bytes.length < prefix.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if (bytes[i] != prefix[i]) return false;
    }
    return true;
  }

  static bool _isWebp(Uint8List bytes) =>
      bytes.length >= 12 &&
      latin1.decode(bytes.sublist(0, 4)) == 'RIFF' &&
      latin1.decode(bytes.sublist(8, 12)) == 'WEBP';

  static bool _validatePng(Uint8List bytes, String name) {
    if (!name.endsWith('.png') ||
        !_hasPrefix(bytes, _pngHeader) ||
        bytes.length < 33) {
      return false;
    }
    final data = bytes.buffer.asByteData(
      bytes.offsetInBytes,
      bytes.lengthInBytes,
    );
    return _validDimensions(data.getUint32(16), data.getUint32(20));
  }

  static bool _validateJpeg(Uint8List bytes, String name) {
    final hasJpegExtension = name.endsWith('.jpg') || name.endsWith('.jpeg');
    return hasJpegExtension &&
        _hasPrefix(bytes, _jpegHeader) &&
        _hasValidJpegDimensions(bytes);
  }

  static bool _hasValidJpegDimensions(Uint8List bytes) {
    var offset = 2;
    while (offset + 8 < bytes.length) {
      if (bytes[offset] != 255) {
        offset++;
        continue;
      }
      final marker = bytes[offset + 1];
      offset += 2;
      if (marker == 0xd9 || marker == 0xda) return false;
      if (_isStandaloneJpegMarker(marker)) continue;

      final segmentLength = (bytes[offset] << 8) + bytes[offset + 1];
      if (segmentLength < 2 || offset + segmentLength > bytes.length) {
        return false;
      }
      if (const [0xc0, 0xc1, 0xc2].contains(marker)) {
        final height = (bytes[offset + 3] << 8) + bytes[offset + 4];
        final width = (bytes[offset + 5] << 8) + bytes[offset + 6];
        return _validDimensions(width, height);
      }
      offset += segmentLength;
    }
    return false;
  }

  static bool _isStandaloneJpegMarker(int marker) =>
      marker == 0 ||
      marker == 255 ||
      marker == 0xd8 ||
      (marker >= 0xd0 && marker <= 0xd7);

  static bool _validDimensions(int width, int height) =>
      width > 0 && height > 0 && width * height <= 24000000;

  static bool _validateText(Uint8List bytes, String name) {
    if (!(name.endsWith('.txt') || name.endsWith('.md')) || bytes.contains(0)) {
      return false;
    }
    try {
      utf8.decode(bytes);
      return true;
    } catch (_) {
      return false;
    }
  }

  static void validate(PickedFile f) {
    final b = f.bytes;
    if (b.isEmpty || b.length > maxBytes) {
      throw const AppFailure('Archivo vacío o mayor de 15 MB.');
    }
    final name = f.name.toLowerCase();
    bool starts(List<int> magic) => _hasPrefix(b, magic);
    var valid = false;
    switch (f.mime) {
      case 'application/pdf':
        valid =
            name.endsWith('.pdf') &&
            starts([37, 80, 68, 70, 45]) &&
            latin1
                .decode(b.sublist(b.length > 2048 ? b.length - 2048 : 0))
                .contains('%%EOF');
      case 'image/png':
        valid = _validatePng(b, name);
      case 'image/jpeg':
        valid = _validateJpeg(b, name);
      case 'image/webp':
        valid = name.endsWith('.webp') && b.length >= 30 && _isWebp(b);
        if (valid && latin1.decode(b.sublist(12, 16)) == 'VP8X') {
          final w = 1 + b[24] + (b[25] << 8) + (b[26] << 16),
              h = 1 + b[27] + (b[28] << 8) + (b[29] << 16);
          valid = w * h <= 24000000;
        }
      case 'text/plain':
        valid = _validateText(b, name);
    }
    if (!valid) {
      throw const AppFailure(
        'El contenido del archivo no coincide con su formato o supera los límites permitidos.',
      );
    }
  }
}
