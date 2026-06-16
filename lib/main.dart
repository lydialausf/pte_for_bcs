import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'grammar_checker_screen.dart';
import 'sentence_utils.dart';

void main() => runApp(const PtePracticeApp());

class PtePracticeApp extends StatelessWidget {
  const PtePracticeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PTE Practice',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF3F4F6),
      ),
      home: const PracticeHomePage(),
    );
  }
}

class PteQuestion {
  final String section, title, topic, prompt;
  final List<String> model;
  final List<List<String>> keywords;
  final List<String> phraseBank;

  PteQuestion({
    required this.section,
    required this.title,
    required this.topic,
    required this.prompt,
    required this.model,
    required this.keywords,
    required this.phraseBank,
  });

  factory PteQuestion.fromJson(Map<String, dynamic> json) => PteQuestion(
    section: json['section'],
    title: json['title'],
    topic: json['topic'],
    prompt: json['prompt'],
    model: List<String>.from(json['model']),
    keywords: (json['keywords'] as List)
        .map((e) => List<String>.from(e))
        .toList(),
    phraseBank: List<String>.from(json['phraseBank']),
  );
}

class CheckResult {
  final double meaning;
  final double similarity;
  const CheckResult(this.meaning, this.similarity);
}

class PracticeHomePage extends StatefulWidget {
  const PracticeHomePage({super.key});
  @override
  State<PracticeHomePage> createState() => _PracticeHomePageState();
}

class _PracticeHomePageState extends State<PracticeHomePage> {
  List<PteQuestion> allQuestions = [];
  List<PteQuestion> visibleQuestions = [];
  List<TextEditingController> controllers = [];
  List<CheckResult?> results = [];
  int currentIndex = 0;
  String selectedSection = 'All sections';
  bool showModels = false, showKeyMeaning = false, showModelParagraph = false;

  @override
  void initState() {
    super.initState();
    loadQuestions();
  }

  Future<void> loadQuestions() async {
    final raw = await rootBundle.loadString('assets/questions.json');
    final data = jsonDecode(raw);
    final loaded = (data['questions'] as List)
        .map((e) => PteQuestion.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    setState(() {
      allQuestions = loaded;
      visibleQuestions = loaded;
      setupControllers();
    });
  }

  void setupControllers() {
    for (final c in controllers) {
      c.dispose();
    }
    controllers = [];
    results = [];
    if (visibleQuestions.isEmpty) {
      currentIndex = 0;
      return;
    }
    if (currentIndex >= visibleQuestions.length) {
      currentIndex = 0;
    }
    controllers = List.generate(
      visibleQuestions[currentIndex].model.length,
      (_) => TextEditingController(),
    );
    results = List.generate(
      visibleQuestions[currentIndex].model.length,
      (_) => null,
    );
    showModels = showKeyMeaning = showModelParagraph = false;
  }

  List<String> get sections => [
    'All sections',
    ...allQuestions.map((q) => q.section).toSet(),
  ];

  bool get hasQuestions => visibleQuestions.isNotEmpty;

  int? get selectedQuestionIndex {
    if (!hasQuestions) return null;
    return currentIndex.clamp(0, visibleQuestions.length - 1);
  }

  PteQuestion get q => visibleQuestions[currentIndex];

  void changeSection(String section) {
    setState(() {
      selectedSection = section;
      visibleQuestions = section == 'All sections'
          ? allQuestions
          : allQuestions.where((q) => q.section == section).toList();
      currentIndex = 0;
      setupControllers();
    });
  }

  String normalize(String text) => normalizeText(text);

  List<String> tokens(String text) {
    const stop = {
      'the',
      'a',
      'an',
      'and',
      'or',
      'to',
      'of',
      'in',
      'on',
      'for',
      'with',
      'that',
      'this',
      'these',
      'those',
      'is',
      'are',
      'was',
      'were',
      'be',
      'being',
      'been',
      'it',
      'they',
      'their',
      'people',
      'doing',
      'xx',
    };
    return normalize(
      text,
    ).split(' ').where((w) => w.isNotEmpty && !stop.contains(w)).toList();
  }

  bool wordMatch(String text, String keyword) {
    final t = normalize(text), k = normalize(keyword);
    if (t.contains(k)) return true;
    final parts = k.split(' ').where((p) => p.isNotEmpty).toList();
    if (parts.length == 1) return t.contains(parts.first);
    return parts.where((p) => t.contains(p)).length >=
        (parts.length * 0.6).ceil();
  }

  double meaningScore(String text, List<String> keywords) {
    if (text.trim().isEmpty) return 0;
    return keywords.where((k) => wordMatch(text, k)).length / keywords.length;
  }

  double similarityScore(String user, String model) {
    final u = tokens(user).toSet(), m = tokens(model).toSet();
    if (u.isEmpty || m.isEmpty) return 0;
    final overlap = u.where(m.contains).length;
    final precision = overlap / u.length, recall = overlap / m.length;
    return precision + recall == 0
        ? 0
        : (2 * precision * recall) / (precision + recall);
  }

  void checkAnswers() {
    if (!hasQuestions) return;
    setState(() {
      results = List.generate(
        q.model.length,
        (i) => CheckResult(
          meaningScore(controllers[i].text, q.keywords[i]),
          similarityScore(controllers[i].text, q.model[i]),
        ),
      );
    });
  }

  String similarityLevel(double score) {
    if (score >= 0.75) return 'Very close';
    if (score >= 0.55) return 'Close enough';
    if (score >= 0.35) return 'Somewhat similar';
    return 'Quite different';
  }

  void reset() {
    if (!hasQuestions) return;
    setState(() {
      for (final c in controllers) {
        c.clear();
      }
      results = List.generate(q.model.length, (_) => null);
      showModels = showKeyMeaning = showModelParagraph = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (allQuestions.isEmpty) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (visibleQuestions.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('PTE Sentence Practice'),
          backgroundColor: const Color(0xFFDBEAFE),
          actions: [
            IconButton(
              tooltip: 'Open grammar checker',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const GrammarCheckerScreen(),
                ),
              ),
              icon: const Icon(Icons.edit_note),
            ),
          ],
        ),
        body: const Center(
          child: Text('No questions are available for this selection.'),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('PTE Sentence Practice'),
        backgroundColor: const Color(0xFFDBEAFE),
        actions: [
          IconButton(
            tooltip: 'Open grammar checker',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => const GrammarCheckerScreen(),
              ),
            ),
            icon: const Icon(Icons.edit_note),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _card(
              Text(
                'Full 17-question app. Grammar checker is removed because offline grammar checking is not reliable. '
                'Use meaning score and similarity score to practise flexible sentences.',
                style: TextStyle(color: Colors.grey.shade800, height: 1.4),
              ),
            ),
            const SizedBox(height: 12),
            _selectors(),
            const SizedBox(height: 12),
            _practiceCard(),
          ],
        ),
      ),
    );
  }

  Widget _card(Widget child) => Card(
    elevation: 0,
    color: Colors.white,
    child: Padding(padding: const EdgeInsets.all(16), child: child),
  );

  Widget _selectors() => _card(
    Column(
      children: [
        DropdownButtonFormField<String>(
          initialValue: selectedSection,
          decoration: const InputDecoration(
            labelText: 'Section',
            border: OutlineInputBorder(),
          ),
          items: sections
              .map((s) => DropdownMenuItem(value: s, child: Text(s)))
              .toList(),
          onChanged: (v) => v == null ? null : changeSection(v),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          initialValue: selectedQuestionIndex,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Question',
            border: OutlineInputBorder(),
          ),
          selectedItemBuilder: (context) => visibleQuestions
              .map(
                (question) => Text(
                  question.title,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              )
              .toList(),
          items: List.generate(
            visibleQuestions.length,
            (i) => DropdownMenuItem(
              value: i,
              child: Text(
                visibleQuestions[i].title,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ),
          onChanged: hasQuestions
              ? (v) => setState(() {
                  currentIndex = v ?? 0;
                  setupControllers();
                })
              : null,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonal(
                onPressed: hasQuestions
                    ? () => setState(() {
                        currentIndex = Random().nextInt(
                          visibleQuestions.length,
                        );
                        setupControllers();
                      })
                    : null,
                child: const Text('Random'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: reset,
                child: const Text('Reset'),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _practiceCard() => _card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Chip(
          label: Text(
            '${q.section} | Question ${currentIndex + 1} of ${visibleQuestions.length}',
          ),
          backgroundColor: const Color(0xFFEFF6FF),
        ),
        const SizedBox(height: 8),
        Text(
          q.title,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          'Suitable topics: ${q.topic}',
          style: TextStyle(color: Colors.grey.shade700),
        ),
        const SizedBox(height: 12),
        _box(
          '${q.prompt}\n\n${List.generate(q.model.length, (i) => '${i + 1}) Write your own sentence here.').join('\n\n')}',
          const Color(0xFFF9FAFB),
          const Color(0xFFD1D5DB),
        ),
        const SizedBox(height: 12),
        _box(
          'Phrase bank: ${q.phraseBank.join(' / ')}',
          const Color(0xFFF0FDF4),
          const Color(0xFFBBF7D0),
        ),
        const SizedBox(height: 12),
        ...List.generate(q.model.length, _answerBox),
        _buttons(),
        if (showModelParagraph)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _box(
              'Model paragraph:\n${q.model.join(' ')}',
              const Color(0xFFFFF7ED),
              const Color(0xFFFED7AA),
            ),
          ),
      ],
    ),
  );

  Widget _box(String text, Color bg, Color border) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: border),
    ),
    child: Text(text, style: const TextStyle(height: 1.45)),
  );

  Widget _answerBox(int i) {
    final r = results[i];
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sentence ${i + 1}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controllers[i],
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              hintText: 'Use your own words. Keep the meaning close.',
              border: OutlineInputBorder(),
            ),
          ),
          _missingWords(i),
          if (r != null) ...[
            const SizedBox(height: 10),
            _score(
              'Meaning score',
              r.meaning,
              'Key meaning: ${q.keywords[i].join(' / ')}',
              Colors.blue,
            ),
            const SizedBox(height: 8),
            _score(
              'Similarity score',
              r.similarity,
              '${similarityLevel(r.similarity)}. Similarity checks wording only.',
              Colors.deepPurple,
            ),
            const SizedBox(height: 8),
            Text(
              r.meaning >= 0.45
                  ? 'Accepted: key meaning is close enough.'
                  : 'Not yet: include more key meaning words.',
              style: TextStyle(
                color: r.meaning >= 0.45
                    ? Colors.green.shade700
                    : Colors.orange.shade800,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
          if (showKeyMeaning) ...[
            const SizedBox(height: 10),
            _box(
              'Key meaning to include:\n${q.keywords[i].join(' / ')}',
              const Color(0xFFEFF6FF),
              const Color(0xFFBFDBFE),
            ),
          ],
          if (showModels) ...[
            const SizedBox(height: 10),
            _box(
              'Model sentence:\n${q.model[i]}',
              const Color(0xFFFFF7ED),
              const Color(0xFFFED7AA),
            ),
          ],
        ],
      ),
    );
  }

  Widget _missingWords(int i) {
    if (results[i] == null) return const SizedBox.shrink();
    final text = controllers[i].text;
    if (text.trim().isEmpty) return const SizedBox.shrink();

    final missing = findMissingWords(text, q.model[i]);
    if (missing.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text(
          'All model words included.',
          style: TextStyle(
            color: Colors.green.shade700,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Missing words (${missing.length}):',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.red.shade800,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: missing
                  .map(
                    (word) => Chip(
                      label: Text(word),
                      backgroundColor: const Color(0xFFFEE2E2),
                      side: BorderSide(color: Colors.red.shade200),
                      visualDensity: VisualDensity.compact,
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _score(
    String title,
    double score,
    String subtitle,
    MaterialColor color,
  ) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color.shade50,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.shade100),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$title: ${(score * 100).round()}%',
          style: TextStyle(fontWeight: FontWeight.bold, color: color.shade800),
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: score.clamp(0, 1), minHeight: 8),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: TextStyle(color: Colors.grey.shade800, height: 1.35),
        ),
      ],
    ),
  );

  Widget _buttons() => Column(
    children: [
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: checkAnswers,
          child: const Text(
            'Check meaning + similarity',
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
      ),
      const SizedBox(height: 8),
      Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => setState(() => showKeyMeaning = !showKeyMeaning),
              child: Text(
                showKeyMeaning ? 'Hide key meaning' : 'Show key meaning',
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => setState(() => showModels = !showModels),
              child: Text(
                showModels ? 'Hide model' : 'Show model',
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () =>
                  setState(() => showModelParagraph = !showModelParagraph),
              child: const Text(
                'Model paragraph',
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonal(
              onPressed: () => setState(() {
                currentIndex = (currentIndex + 1) % visibleQuestions.length;
                setupControllers();
              }),
              child: const Text(
                'Next',
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
