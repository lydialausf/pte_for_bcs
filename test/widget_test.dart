// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pte_for_bcs/main.dart';
import 'package:pte_for_bcs/sentence_utils.dart';

void main() {
  testWidgets('Practice app shows loading indicator while questions load', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PtePracticeApp());

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('question dropdown resets invalid index to a valid value', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PtePracticeApp());
    await tester.pump();

    final state = tester.state(find.byType(PracticeHomePage)) as dynamic;
    final question = PteQuestion(
      section: 'Test section',
      title: 'Test title',
      topic: 'Test topic',
      prompt: 'Test prompt',
      model: ['Example sentence'],
      keywords: [
        ['example'],
      ],
      phraseBank: ['example'],
    );

    state.setState(() {
      state.allQuestions = [question];
      state.visibleQuestions = [question];
      state.currentIndex = 99;
      state.setupControllers();
    });
    await tester.pump();

    expect(find.byType(DropdownButtonFormField<int>), findsOneWidget);
    expect(state.currentIndex, 0);
    expect(state.selectedQuestionIndex, 0);
  });

  test('findMissingWords lists model words not present in user input', () {
    const model =
        'Doing (XX) takes people beyond daily life, letting them meet new things they seldom see, like new cultures and ideas.';

    expect(findMissingWords('', model), isEmpty);
    expect(
      findMissingWords('Doing XX', model),
      [
        'takes',
        'people',
        'beyond',
        'daily',
        'life',
        'letting',
        'them',
        'meet',
        'new',
        'things',
        'they',
        'seldom',
        'see',
        'like',
        'cultures',
        'and',
        'ideas',
      ],
    );
    expect(findMissingWords(model, model), isEmpty);
  });
}
