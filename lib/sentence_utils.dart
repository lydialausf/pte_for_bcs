String normalizeText(String text) => text
    .toLowerCase()
    .replaceAll(RegExp(r"[’']"), '')
    .replaceAll(RegExp(r'[.,!?;:()]'), '')
    .replaceAll(RegExp(r'\bxx\b'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

bool hasWord(String text, String word) =>
    RegExp(r'\b' + RegExp.escape(word) + r'\b').hasMatch(normalizeText(text));

List<String> findMissingWords(String user, String model) {
  final userNorm = normalizeText(user);
  if (userNorm.isEmpty) return const [];

  final seen = <String>{};
  final missing = <String>[];
  for (final word in normalizeText(model).split(' ')) {
    if (word.isEmpty || seen.contains(word)) continue;
    seen.add(word);
    if (!hasWord(userNorm, word)) missing.add(word);
  }
  return missing;
}
