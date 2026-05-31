class GrammarSuggestion {
  final String corrected;
  final String rule;
  final String explanation;
  final String difficulty;

  const GrammarSuggestion({
    required this.corrected,
    required this.rule,
    required this.explanation,
    required this.difficulty,
  });

  factory GrammarSuggestion.fromJson(Map<String, dynamic> json) {
    return GrammarSuggestion(
      corrected: json['corrected'] as String,
      rule: json['rule'] as String,
      explanation: json['explanation'] as String,
      difficulty: json['difficulty'] as String,
    );
  }
}

class GrammarResult {
  final List<GrammarSuggestion> suggestions;

  const GrammarResult({required this.suggestions});

  factory GrammarResult.fromJson(Map<String, dynamic> json) {
    return GrammarResult(
      suggestions: (json['suggestions'] as List)
          .map(
            (item) => GrammarSuggestion.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}
