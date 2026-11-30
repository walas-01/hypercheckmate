import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hypercheckmate/main.dart';

void main() {
  test('catalog keeps accents and generates valid random targets', () {
    final json = jsonDecode(
      File('hypercheckmate_rules.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final entries = (json['rules'] as List).cast<Map<String, dynamic>>();
    expect(entries.map((r) => r['id']).toSet().length, entries.length);
    expect(
      File('hypercheckmate_rules.json').readAsStringSync(),
      isNot(contains('?')),
    );
    final rules = {for (final entry in entries) entry['id']: GameRule(entry)};
    expect(
      rules['treasure_chest']!.resolvedDescription,
      contains('instantáneamente'),
    );
    final random = Random(1);
    for (var i = 0; i < 100; i++) {
      final rank = generateTargets(rules['blizzard']!, random).single;
      expect(int.parse(rank), inInclusiveRange(1, 8));
      final square = generateTargets(rules['treasure_chest']!, random).single;
      expect(int.parse(square.substring(1)), inInclusiveRange(3, 6));
      expect(
        generateTargets(rules['frozen']!, random).single,
        matches(RegExp(r'^[A-H]$')),
      );
    }
  });

  test('permanent rules are excluded except accumulating pits', () {
    GameRule rule(String id) => GameRule({
      'id': id,
      'name': id,
      'description': '',
      'duration': 0,
      'is_instant': true,
      'permanent': true,
      'affected_player': 'both',
      'random_target': null,
      'random_count': 0,
    });
    final permanent = [
      ActiveRule(rule('paladins'), [], 'Blancas'),
      ActiveRule(rule('bottomless_pit'), ['A1'], 'Blancas'),
      ActiveRule(rule('evolution'), [], 'Negras'),
      ActiveRule(rule('early_promotion'), [], 'Blancas'),
    ];
    final excluded = excludedRuleIds([], permanent, 'other');
    expect(excluded, containsAll(['paladins', 'early_promotion', 'other']));
    expect(excluded, isNot(contains('bottomless_pit')));
    expect(excluded, isNot(contains('evolution')));
    expect(excludedRuleIds([], permanent, 'evolution'), contains('evolution'));
    expect(
      excludedRuleIds([], permanent, 'bottomless_pit'),
      contains('bottomless_pit'),
    );
  });

  test('only target placeholders are underlined', () {
    final result = targetDescriptionSpans(
      'Fila {0}, columna {1}, casilla {2}, turno 2.',
      ['2', 'F', 'C2'],
    );
    final spans = result.children!.cast<TextSpan>();
    expect(
      spans
          .where((span) => span.style?.decoration == TextDecoration.underline)
          .map((span) => span.text),
      ['2', 'F', 'C2'],
    );
    expect(spans.last.text, ', turno 2.');
  });

  testWidgets('black hole asks for a square and shows it on its card', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final json = jsonDecode(
      File('hypercheckmate_rules.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final blackHole = GameRule(
      (json['rules'] as List).cast<Map<String, dynamic>>().firstWhere(
        (rule) => rule['id'] == 'black_hole',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(home: TurnScreen(rulesForTesting: [blackHole])),
    );
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.widgetWithText(FilledButton, 'Siguiente turno'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Agujero Negro'), findsOneWidget);
    await tester.tap(find.byType(OutlinedButton).first);
    await tester.pumpAndSettle();
    expect(find.text('Elige una casilla vacía'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'c2');
    await tester.pump();
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            (widget.textSpan?.toPlainText().contains('casilla C2') ?? false),
      ),
      findsOneWidget,
    );
  });
  testWidgets('switches turns and moves between bottom corners', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const ChessCompanionApp());
    await tester.pumpAndSettle();

    final button = find.widgetWithText(FilledButton, 'Siguiente turno');
    expect(find.text('Turno de las Blancas'), findsOneWidget);
    expect(find.text('Turno de las Negras'), findsNothing);
    final initialPosition = tester.getTopLeft(button);

    await tester.tap(button);
    await tester.pump();
    expect(find.text('Turno de las Negras'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 150));
    final midwayPosition = tester.getTopLeft(button);
    await tester.pumpAndSettle();
    final blackPosition = tester.getTopLeft(button);
    expect(blackPosition.dx, greaterThan(initialPosition.dx));
    expect(midwayPosition.dx, greaterThan(initialPosition.dx));
    expect(midwayPosition.dx, lessThan(blackPosition.dx));
    expect(blackPosition.dy, initialPosition.dy);

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Turno de las Blancas'), findsOneWidget);
    expect(tester.getTopLeft(button), initialPosition);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Blancas: elige una regla'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNWidgets(3));
  });
}
