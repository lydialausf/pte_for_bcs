import 'dart:async';

import 'package:flutter/material.dart';

import 'grammar_models.dart';
import 'grammar_service.dart';

class GrammarCheckerScreen extends StatefulWidget {
  const GrammarCheckerScreen({super.key});

  @override
  State<GrammarCheckerScreen> createState() => _GrammarCheckerScreenState();
}

class _GrammarCheckerScreenState extends State<GrammarCheckerScreen> {
  final TextEditingController _controller = TextEditingController();
  final GrammarService _grammarService = const GrammarService(
    baseUrl: 'http://localhost:8000',
  );

  static const Duration _checkCooldown = Duration(seconds: 10);

  bool _isChecking = false;
  List<GrammarSuggestion> _suggestions = [];
  DateTime? _cooldownUntil;
  Timer? _cooldownTimer;

  bool get _isCooldownActive {
    if (_cooldownUntil == null) {
      return false;
    }
    return DateTime.now().isBefore(_cooldownUntil!);
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownUntil = DateTime.now().add(_checkCooldown);
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer(_checkCooldown, () {
      if (!mounted) return;
      setState(() {
        _cooldownUntil = null;
      });
    });
  }

  Future<void> _checkGrammar() async {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a sentence first.')),
      );
      return;
    }

    if (_isCooldownActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please wait a few seconds before checking again.'),
        ),
      );
      return;
    }

    setState(() {
      _isChecking = true;
      _suggestions = [];
    });

    _startCooldown();

    try {
      final result = await _grammarService.checkGrammar(text);
      if (!mounted) return;
      setState(() {
        _suggestions = result.suggestions;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Grammar check failed. Please try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isChecking = false;
        });
      }
    }
  }

  void _clear() {
    _controller.clear();
    setState(() {
      _suggestions = [];
    });
  }

  void _applySuggestion(GrammarSuggestion suggestion) {
    _controller.text = suggestion.corrected;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Grammar Checker'),
        backgroundColor: const Color(0xFFDBEAFE),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Practice grammar',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Type a sentence, check it, and learn the rule behind the correction.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _controller,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'Your sentence',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: (_isChecking || _isCooldownActive)
                        ? null
                        : _checkGrammar,
                    child: _isChecking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : _isCooldownActive
                        ? const Text('Check grammar')
                        : const Text('Check grammar'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _clear,
                    child: const Text('Reset'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _suggestions.isEmpty
                  ? const Center(child: Text('No grammar suggestions yet.'))
                  : ListView.builder(
                      itemCount: _suggestions.length,
                      itemBuilder: (context, index) {
                        final suggestion = _suggestions[index];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Suggestion ${index + 1}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                    ),
                                    Chip(label: Text(suggestion.difficulty)),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Original sentence:',
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                                Text(_controller.text),
                                const SizedBox(height: 10),
                                Text(
                                  'Corrected sentence:',
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                                Text(
                                  suggestion.corrected,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Rule:',
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                                Text(suggestion.rule),
                                const SizedBox(height: 10),
                                Text(
                                  'Explanation:',
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                                Text(suggestion.explanation),
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.tonal(
                                    onPressed: () =>
                                        _applySuggestion(suggestion),
                                    child: const Text('Use this correction'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
