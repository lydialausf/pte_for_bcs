import 'dart:convert';

import 'package:http/http.dart' as http;

import 'grammar_models.dart';

class GrammarService {
  final String baseUrl;

  const GrammarService({required this.baseUrl});

  Future<GrammarResult> checkGrammar(String text) async {
    final response = await http.post(
      Uri.parse('$baseUrl/grammar-check'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'text': text}),
    );

    if (response.statusCode != 200) {
      throw Exception('Grammar check failed: ${response.body}');
    }

    return GrammarResult.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }
}
