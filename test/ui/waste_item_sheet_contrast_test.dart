import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saitama_gomi/app.dart';
import 'package:saitama_gomi/domain/waste_item.dart';
import 'package:saitama_gomi/features/dictionary/waste_item_sheet.dart';
import 'package:saitama_gomi/providers.dart';

double _contrast(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  return (math.max(first, second) + 0.05) / (math.min(first, second) + 0.05);
}

void main() {
  const actions = {
    'smallAppliance': '回収ボックスの場所を見る',
    'oversized': '料金と申込み方法を見る',
  };

  for (final brightness in Brightness.values) {
    for (final action in actions.entries) {
      testWidgets('ガラスの詳細シートの操作ピル ${brightness.name} ${action.key}', (
        tester,
      ) async {
        final item = WasteItem.fromJson({
          'name': '検証品目',
          'category': action.key,
          'categoryLabel': '検証区分',
        });
        await tester.pumpWidget(
          ProviderScope(
            overrides: [liquidGlassProvider.overrideWithValue(true)],
            child: MaterialApp(
              theme: SaitamaGomiApp.themeOf(brightness),
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showWasteItemSheet(
                      context,
                      item: item,
                      manualUrl: 'https://example.com',
                    ),
                    child: const Text('詳細を開く'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('詳細を開く'));
        await tester.pumpAndSettle();

        final label = find.text(action.value);
        final pill = find
            .ancestor(of: label, matching: find.byType(Material))
            .first;
        final glass = tester.widget<DecoratedBox>(
          find.ancestor(of: pill, matching: find.byType(DecoratedBox)).first,
        );
        final fill = (glass.decoration as BoxDecoration).color!;
        final backdrop = brightness == Brightness.light
            ? Colors.black
            : Colors.white;
        final sheet = Color.alphaBlend(fill, backdrop);
        final pillColor = tester.widget<Material>(pill).color!;
        final labelColor = DefaultTextStyle.of(
          tester.element(label),
        ).style.color!;

        expect(pillColor.a, 1);
        expect(_contrast(pillColor, sheet), greaterThanOrEqualTo(3));
        expect(_contrast(labelColor, pillColor), greaterThanOrEqualTo(4.5));

        final unfocused =
            tester.widget<Material>(pill).shape! as OutlinedBorder;
        expect(unfocused.side, BorderSide.none);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        final focused = tester.widget<Material>(pill).shape! as OutlinedBorder;
        expect(focused.side.width, greaterThanOrEqualTo(2));
        expect(
          _contrast(focused.side.color, pillColor),
          greaterThanOrEqualTo(3),
        );
      });
    }
  }
}
