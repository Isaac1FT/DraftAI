import '../../notes/domain/entities.dart';
import '../../notes/domain/ports.dart';

/// Parses and validates quiz questions returned by an AI provider.
List<AiQuizQuestion> parseAiQuizQuestions(Object? rawQuestions) {
  if (rawQuestions is! List ||
      rawQuestions.length < 3 ||
      rawQuestions.length > 5) {
    throw const AppFailure('La IA devolvió un cuestionario incompleto.');
  }
  final questions = <AiQuizQuestion>[];
  for (final raw in rawQuestions) {
    if (raw is! Map) {
      throw const AppFailure('La IA devolvió una pregunta no válida.');
    }
    final prompt = raw['question'];
    final rawOptions = raw['options'];
    final answerIndex = raw['answerIndex'];
    final explanation = raw['explanation'];
    if (prompt is! String ||
        prompt.trim().isEmpty ||
        rawOptions is! List ||
        rawOptions.length != 4 ||
        answerIndex is! int ||
        answerIndex < 0 ||
        answerIndex >= 4 ||
        (explanation != null && explanation is! String) ||
        rawOptions.any(
          (option) => option is! String || option.trim().isEmpty,
        )) {
      throw const AppFailure('La IA devolvió una pregunta no válida.');
    }
    final options = rawOptions
        .cast<String>()
        .map((option) => option.trim())
        .toList();
    if (options.map((option) => option.toLowerCase()).toSet().length != 4) {
      throw const AppFailure('La IA devolvió opciones repetidas.');
    }
    questions.add(
      AiQuizQuestion(
        prompt: prompt.trim(),
        options: options,
        answerIndex: answerIndex,
        explanation: explanation is String ? explanation.trim() : '',
      ),
    );
  }
  return questions;
}
