import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saitama_gomi/data/waste_dictionary.dart';
import 'package:saitama_gomi/domain/sorting_change.dart';
import 'package:saitama_gomi/features/dictionary/dictionary_page.dart';
import 'package:saitama_gomi/ui/paren_wrap.dart';
import 'package:saitama_gomi/ui/widgets/category_pill.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_app.dart';

void main() {
  testWidgets('最初は全品目が並ぶ', (tester) async {
    await pumpApp(tester, const DictionaryPage());

    expect(find.text('ペットボトル'), findsOneWidget);
    expect(find.text('カーペット'), findsOneWidget);
    expect(find.text('たんす'), findsOneWidget);
  });

  testWidgets('品目名で絞り込める', (tester) async {
    await pumpApp(tester, const DictionaryPage());

    await tester.enterText(find.byType(TextField), 'ペット');
    await tester.pumpAndSettle();

    expect(find.text('ペットボトル'), findsOneWidget);
    // 「カーペット」も「ペット」を含むので残る。
    expect(find.text('カーペット'), findsOneWidget);
    // 含まないものは消える。
    expect(find.text('たんす'), findsNothing);
  });

  testWidgets('出し先と注意点を表示する', (tester) async {
    await pumpApp(tester, const DictionaryPage());

    // 出し先はピルに収まる短い名前で出す（'資源物1類'→'資源1'）。
    expect(find.text('資源1'), findsOneWidget);
    expect(find.text('中をすすいで'), findsOneWidget);
  });

  testWidgets('収集日を持たない出し先も出す', (tester) async {
    await pumpApp(tester, const DictionaryPage());

    // 粗大ごみは5区分に入らないが、利用者が知りたいのはむしろここ。
    // 12文字ある正式名はピルに収まらないので、短縮名で出す。
    expect(find.text('たんす'), findsOneWidget);
    expect(find.text('粗大'), findsOneWidget);
  });

  testWidgets('該当が無ければその旨を伝える', (tester) async {
    await pumpApp(tester, const DictionaryPage());

    await tester.enterText(find.byType(TextField), 'あるはずのない品目');
    await tester.pumpAndSettle();

    expect(find.textContaining('一覧にありません'), findsOneWidget);
  });

  testWidgets('入力を消せる', (tester) async {
    await pumpApp(tester, const DictionaryPage());

    await tester.enterText(find.byType(TextField), 'ペット');
    await tester.pumpAndSettle();
    expect(find.text('たんす'), findsNothing);

    await tester.tap(find.byTooltip('入力を消す'));
    await tester.pumpAndSettle();

    expect(find.text('たんす'), findsOneWidget);
  });

  testWidgets('五十音の見出しと索引が出る', (tester) async {
    await pumpApp(tester, const DictionaryPage());

    // 市の早見表が付けているかなを行にまとめて区切りに使う。
    // 見出しは「か行」、索引は「か」と書き分ける。
    for (final head in ['か', 'た', 'は']) {
      expect(find.text('$head行'), findsOneWidget);
      expect(find.text(head), findsOneWidget);
    }
  });

  group('五十音の索引', () {
    // 行をまたぐように品目を持たせて、索引の動きを見られるようにする。
    final dictionary = WasteDictionary.fromJson({
      'source': 'テスト用の分別早見表',
      'sourceUrl': '',
      'items': [
        for (final kana in ['あ', 'い', 'か', 'き', 'た', 'ち', 'な', 'に'])
          for (var i = 0; i < 6; i++)
            {
              'name': '$kana$i品目',
              'kanaHead': kana,
              'category': 'burnable',
              'categoryLabel': 'もえるごみ',
              'note': '',
            },
      ],
    });

    Future<void> pump(WidgetTester tester) =>
        pumpApp(tester, const DictionaryPage(), dictionary: dictionary);

    /// 右端の索引に並んでいる文字。一覧の見出しと紛れないよう、
    /// 画面の右端にあるものだけを拾う。
    List<String> indexHeads(WidgetTester tester) {
      final width = tester.view.physicalSize.width;
      return tester
          .widgetList<Text>(find.byType(Text))
          .where((t) => t.data != null && t.data!.length == 1)
          .where((t) => tester.getCenter(find.byWidget(t)).dx > width - 40)
          .map((t) => t.data!)
          .toList();
    }

    /// 索引の中で丸が付いている行。現在地はひとつだけのはず。
    String? circled(WidgetTester tester) {
      final circles = find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).shape == BoxShape.circle,
      );
      if (circles.evaluate().length != 1) return null;
      return tester
          .widget<Text>(
            find.descendant(of: circles, matching: find.byType(Text)),
          )
          .data;
    }

    testWidgets('索引は行だけを並べる', (tester) async {
      await pump(tester);

      // かな1文字ごとに並べると43個になって1つが小さくなりすぎるので、
      // iOSの連絡先と同じく行でまとめる。
      expect(indexHeads(tester), ['あ', 'か', 'た', 'な']);
    });

    testWidgets('一覧の見出しは行で切る', (tester) async {
      await pump(tester);

      // 索引の「あ」と見分けられるよう、見出しには行を付ける。
      expect(find.text('あ行'), findsOneWidget);
      // 「い」で改めて区切らない。あ行の中に続けて並ぶ。
      expect(find.text('い行'), findsNothing);
      expect(find.text('い'), findsNothing);
      expect(find.text('あ0品目'), findsOneWidget);
      expect(find.text('い0品目'), findsOneWidget);
    });

    testWidgets('現在地に丸が付く', (tester) async {
      await pump(tester);

      expect(circled(tester), 'あ');
    });

    testWidgets('最後の行も選べる', (tester) async {
      // わ行のように件数が少ない最後の行は、一番下まで送っても
      // 見出しが画面の上端まで来ない。スクロール位置から現在地を
      // 拾っていると手前の行のままになり、選べなくなってしまう。
      final tail = WasteDictionary.fromJson({
        'source': 'テスト用の分別早見表',
        'sourceUrl': '',
        'items': [
          for (var i = 0; i < 30; i++)
            {
              'name': 'あ$i品目',
              'kanaHead': 'あ',
              'category': 'burnable',
              'categoryLabel': 'もえるごみ',
              'note': '',
            },
          // 最後の行はたった1件。
          {
            'name': '輪ゴム',
            'kanaHead': 'わ',
            'category': 'burnable',
            'categoryLabel': 'もえるごみ',
            'note': '',
          },
        ],
      });
      await pumpApp(tester, const DictionaryPage(), dictionary: tail);

      await tester.tap(find.text('わ').last);
      await tester.pumpAndSettle();

      expect(circled(tester), 'わ');
      expect(find.text('輪ゴム'), findsOneWidget);
    });

    testWidgets('なぞると触れている行へ送り、行が変わるたびに手応えを返す', (tester) async {
      await pump(tester);

      // 時刻のホイールと同じく、送るたびにクリック感を返す。
      // どこまで来たかを画面から目を離さずに掴めるようにする。
      final clicks = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            clicks.add(call.arguments as String);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      // 索引の「あ」から「た」まで指を滑らせる。
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('あ').last),
      );
      await gesture.moveTo(tester.getCenter(find.text('か').last));
      await tester.pump();
      await gesture.moveTo(tester.getCenter(find.text('た').last));
      await tester.pumpAndSettle();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(circled(tester), 'た');
      expect(find.text('た0品目'), findsOneWidget);
      expect(find.text('あ0品目'), findsNothing);
      // あ→か、か→た と行をまたいだ回数だけ返る。
      // 同じ行をなぞっている間は鳴らさない。
      expect(clicks, [
        'HapticFeedbackType.selectionClick',
        'HapticFeedbackType.selectionClick',
      ]);
    });
  });

  testWidgets('絞り込むと五十音の索引を出さない', (tester) async {
    await pumpApp(tester, const DictionaryPage());

    // 件数が少なくなると行が飛び飛びになって、かえって探しにくいため。
    await tester.enterText(find.byType(TextField), 'ペット');
    await tester.pumpAndSettle();

    // 見出しは残るが、右端の索引は消える。
    expect(find.text('か行'), findsOneWidget);
    expect(find.text('か'), findsNothing);
  });

  testWidgets('出し先のピルは品目名と同じ高さに並ぶ', (tester) async {
    await pumpApp(tester, const DictionaryPage());

    // ピルをtrailingに置くと、下段の行数によって上端に揃ったり
    // 上下の中央に寄ったりして、行ごとに高さが食い違っていた。
    for (final name in ['ペットボトル', 'カーペット', 'たんす']) {
      final tile = find.widgetWithText(ListTile, name);
      final title = tester.getRect(find.text(name));
      final pill = tester.getRect(
        find.descendant(of: tile, matching: find.byType(CategoryPill)),
      );
      expect(pill.center.dy, closeTo(title.center.dy, 0.5), reason: name);
    }
  });

  testWidgets('ピルの右端は見出しの帯の右端に揃う', (tester) async {
    await pumpApp(tester, const DictionaryPage());

    // 帯は行の幅いっぱいに敷くので、行の中身に右の余白を取ると
    // ピルだけが内側に引っ込んで、右のラインが揃わない。
    final band = tester.getRect(find.widgetWithText(Container, 'か行').first);
    for (final name in ['カーペット', 'たんす']) {
      final pill = tester.getRect(
        find.descendant(
          of: find.widgetWithText(ListTile, name),
          matching: find.byType(CategoryPill),
        ),
      );
      expect(pill.right, closeTo(band.right, 0.5), reason: name);
    }
  });

  group('冊子の印', () {
    final dictionary = WasteDictionary.fromJson({
      'source': 'テスト用の分別早見表',
      'sourceUrl': 'https://example.com/manual',
      'items': [
        {
          'name': 'いす',
          'kanaHead': 'い',
          'category': 'nonBurnable',
          'categoryLabel': 'もえないごみ',
          'note': '',
          'marks': ['star2'],
        },
        {
          'name': 'ペットボトル',
          'kanaHead': 'へ',
          'category': 'recyclable1',
          'categoryLabel': '資源物1類',
          'note': '中をすすいで',
        },
        {
          'name': 'アイロン',
          'kanaHead': 'あ',
          'category': 'smallAppliance',
          'categoryLabel': '小型家電',
          'note': '回収ボックスへ',
        },
      ],
    });

    testWidgets('印を持つ品目は押すと詳しい出し方が出る', (tester) async {
      await pumpApp(tester, const DictionaryPage(), dictionary: dictionary);

      // 一覧には「★2」ではなく、何が書いてあるかの手がかりを出す。
      expect(find.text('★2'), findsNothing);
      expect(find.text('大きさで出し方が変わる'), findsOneWidget);

      await tester.tap(find.text('いす'));
      await tester.pumpAndSettle();

      // 冊子の脚注を、冊子を持たない人にも通じる言葉で出す。
      expect(find.textContaining('90cm以上2m未満'), findsOneWidget);
      expect(find.text('市の家庭ごみの出し方マニュアル'), findsOneWidget);
    });

    testWidgets('補足や出し先への案内がない品目は押せない', (tester) async {
      await pumpApp(tester, const DictionaryPage(), dictionary: dictionary);

      // 行に出ている文字がすべてなので、押しても出すものがない。
      final tile = tester.widget<ListTile>(
        find.widgetWithText(ListTile, 'ペットボトル'),
      );
      expect(tile.onTap, isNull);
    });

    testWidgets('印がない小型家電の品目から回収ボックスの場所を開ける', (tester) async {
      await pumpApp(tester, const DictionaryPage(), dictionary: dictionary);

      final tile = find.widgetWithText(ListTile, 'アイロン');
      expect(
        find.descendant(of: tile, matching: find.text('詳しい出し方を見る')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: tile,
          matching: find.byIcon(Icons.warning_amber_rounded),
        ),
        findsNothing,
      );
      await tester.tap(find.text('アイロン'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('回収ボックスの場所を見る'));
      await tester.pumpAndSettle();

      expect(find.text('浦和区の設置場所'), findsOneWidget);
    });
  });

  testWidgets('出典はヘッダから開いたときだけ出す', (tester) async {
    await pumpApp(tester, const DictionaryPage());

    // 品目を探している間はずっと見えている必要がないので、出しっぱなしにしない。
    expect(find.textContaining('テスト用の分別早見表'), findsNothing);

    await tester.tap(find.byTooltip('出典'));
    await tester.pumpAndSettle();
    expect(find.textContaining('テスト用の分別早見表'), findsOneWidget);

    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    expect(find.textContaining('テスト用の分別早見表'), findsNothing);
  });

  testWidgets('出典から資料へ出られる', (tester) async {
    await pumpApp(tester, const DictionaryPage());

    await tester.tap(find.byTooltip('出典'));
    await tester.pumpAndSettle();

    // 要約なので、判断に迷うときのために元の資料へ出られるようにする。
    expect(find.text('資料を見る'), findsOneWidget);
    expect(
      find.descendant(
        of: find.widgetWithText(TextButton, '資料を見る'),
        matching: find.byIcon(Icons.open_in_new),
      ),
      findsOneWidget,
    );
    // タップしても例外にならない（実際に開くかは端末側の責任）。
    await tester.tap(find.text('資料を見る'));
    await tester.pumpAndSettle();
  });

  group('分別が変わったことの知らせ', () {
    testWidgets('切り替え日を過ぎたら出す', (tester) async {
      await pumpApp(
        tester,
        const DictionaryPage(),
        today: DateTime(2026, 10, 1),
      );

      // 一覧の区分だけでは決まらない品目が多いので、一覧を見る前に
      // 気づけるようにする。
      expect(find.text('プラスチックの分別が変わりました'), findsOneWidget);
      expect(find.text('市の最新の案内を見る'), findsOneWidget);
    });

    testWidgets('市が挙げている条件も出す', (tester) async {
      await pumpApp(
        tester,
        const DictionaryPage(),
        today: DateTime(2026, 10, 1),
      );

      // 市が品目を示したのは一部だけ。条件が読めれば、
      // 一覧にない品物についても利用者が自分で判断できる。
      for (final condition in SortingChange.plastic2026.conditions) {
        expect(
          find.text(keepParenthesesTogether(condition)),
          findsOneWidget,
          reason: condition,
        );
      }
    });

    testWidgets('切り替え日の前は出さない', (tester) async {
      await pumpApp(
        tester,
        const DictionaryPage(),
        today: DateTime(2026, 9, 30),
      );

      // まだ表示している分別が正しいので、不安にさせない。
      expect(find.text('プラスチックの分別が変わりました'), findsNothing);
    });

    testWidgets('知らせは消せない', (tester) async {
      await pumpApp(
        tester,
        const DictionaryPage(),
        today: DateTime(2026, 10, 1),
      );

      // 消せてしまうと、条件を見ないまま一覧の区分だけを読み続けることになる。
      expect(find.byIcon(Icons.close), findsNothing);
    });

    group('畳む', () {
      final firstCondition = keepParenthesesTogether(
        SortingChange.plastic2026.conditions.first,
      );

      Future<void> pumpPage(WidgetTester tester) =>
          pumpApp(tester, const DictionaryPage(), today: DateTime(2026, 10, 1));

      void expectCollapsed() {
        // 畳んでも見出しは残す。変わったこと自体は見えたままにする。
        expect(find.text('プラスチックの分別が変わりました'), findsOneWidget);
        expect(find.text(firstCondition), findsNothing);
        expect(find.text('市の最新の案内を見る'), findsNothing);
      }

      testWidgets('見出しを押すと畳め、もう一度押すと広がる', (tester) async {
        await pumpPage(tester);
        expect(find.text(firstCondition), findsOneWidget);

        await tester.tap(find.text('プラスチックの分別が変わりました'));
        await tester.pumpAndSettle();
        expectCollapsed();

        await tester.tap(find.text('プラスチックの分別が変わりました'));
        await tester.pumpAndSettle();
        expect(find.text(firstCondition), findsOneWidget);
      });

      // 送れるだけの長さと、索引が出るだけの行数がある一覧。
      final long = WasteDictionary.fromJson({
        'source': 'テスト用の分別早見表',
        'sourceUrl': '',
        'items': [
          for (final head in ['あ', 'か'])
            for (var i = 0; i < 30; i++)
              {
                'name': '$head$i品目',
                'kanaHead': head,
                'category': 'burnable',
                'categoryLabel': 'もえるごみ',
                'note': '',
              },
        ],
      });

      testWidgets('一覧を送り始めたら畳む', (tester) async {
        await pumpApp(
          tester,
          const DictionaryPage(),
          today: DateTime(2026, 10, 1),
          dictionary: long,
        );
        expect(find.text(firstCondition), findsOneWidget);

        // 広げたままだと、狭い画面では知らせが半分近くを占めて、
        // 一覧が数行しか見えない。
        await tester.drag(find.text('あ0品目'), const Offset(0, -30));
        await tester.pumpAndSettle();
        expectCollapsed();
      });

      testWidgets('索引から飛んだら、指を離したときに畳む', (tester) async {
        await pumpApp(
          tester,
          const DictionaryPage(),
          today: DateTime(2026, 10, 1),
          dictionary: long,
        );

        await tester.tap(find.text('か').last);
        await tester.pumpAndSettle();
        expectCollapsed();
        // 畳んで枠の高さが変わっても、飛んだ先はずれない。
        expect(find.text('か0品目'), findsOneWidget);
      });

      testWidgets('検索欄に触れたら畳む', (tester) async {
        await pumpPage(tester);

        // キーボードが出ると、一覧に残る高さがさらに減る。
        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();
        expectCollapsed();
      });

      group('覚える', () {
        const key = 'flutter.sorting_notice_collapsed_plastic2026';

        Future<bool?> saved() async => (await SharedPreferences.getInstance())
            .getBool('sorting_notice_collapsed_plastic2026');

        testWidgets('見出しを押して畳んだら、次に開いたときも畳んである', (tester) async {
          await pumpPage(tester);
          await tester.tap(find.text('プラスチックの分別が変わりました'));
          await tester.pumpAndSettle();
          expect(await saved(), isTrue);

          await pumpApp(
            tester,
            const DictionaryPage(),
            today: DateTime(2026, 10, 1),
            preferences: {key: true},
          );
          expectCollapsed();
        });

        testWidgets('一覧を送って畳まれただけなら、覚えない', (tester) async {
          // 送っただけで次からずっと畳まれると、条件を一度も読まないままになる。
          await pumpApp(
            tester,
            const DictionaryPage(),
            today: DateTime(2026, 10, 1),
            dictionary: long,
          );
          await tester.drag(find.text('あ0品目'), const Offset(0, -30));
          await tester.pumpAndSettle();
          expectCollapsed();
          expect(await saved(), isNull);
        });

        testWidgets('畳んであるものを広げ直したら、次からは広げて出す', (tester) async {
          await pumpApp(
            tester,
            const DictionaryPage(),
            today: DateTime(2026, 10, 1),
            preferences: {key: true},
          );
          await tester.tap(find.text('プラスチックの分別が変わりました'));
          await tester.pumpAndSettle();
          expect(find.text(firstCondition), findsOneWidget);
          expect(await saved(), isFalse);
        });

        testWidgets('別の変更を畳んだことは、この変更に持ち込まない', (tester) async {
          await pumpApp(
            tester,
            const DictionaryPage(),
            today: DateTime(2026, 10, 1),
            preferences: {'flutter.sorting_notice_collapsed_other': true},
          );
          expect(find.text(firstCondition), findsOneWidget);
        });
      });

      testWidgets('畳んだあとに広げたら、絞り込んでも広げたまま', (tester) async {
        await pumpPage(tester);
        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();

        // 自分で広げ直したものを、画面の作り直しのたびに畳み直さない。
        await tester.tap(find.text('プラスチックの分別が変わりました'));
        await tester.pumpAndSettle();
        expect(find.text(firstCondition), findsOneWidget);
      });
    });
  });

  group('検索履歴', () {
    const historyKey = 'flutter.dictionary_search_history';

    Future<List<String>?> savedHistory() async =>
        (await SharedPreferences.getInstance()).getStringList(
          'dictionary_search_history',
        );

    List<String> visibleChips(WidgetTester tester) => tester
        .widgetList<InputChip>(find.byType(InputChip))
        .map((chip) => (chip.label as Text).data!)
        .toList();

    testWidgets('履歴が0件のときは何も出さない', (tester) async {
      await pumpApp(tester, const DictionaryPage());

      expect(find.byType(InputChip), findsNothing);
      expect(find.byIcon(Icons.history), findsNothing);
    });

    testWidgets('検索語を消したときに履歴へ残り、未入力の検索欄の下に並ぶ', (tester) async {
      await pumpApp(tester, const DictionaryPage());

      await tester.enterText(find.byType(TextField), 'ペット');
      await tester.pumpAndSettle();
      // 入力中はチップを出さず、一覧を広く見せる。
      expect(find.byType(InputChip), findsNothing);

      await tester.tap(find.byTooltip('入力を消す'));
      await tester.pumpAndSettle();

      expect(visibleChips(tester), ['ペット']);
      expect(await savedHistory(), ['ペット']);
    });

    testWidgets('キーボードの検索確定で保存される', (tester) async {
      await pumpApp(tester, const DictionaryPage());

      await tester.enterText(find.byType(TextField), 'たんす');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(await savedHistory(), ['たんす']);
    });

    testWidgets('検索欄からフォーカスが外れたときに保存される', (tester) async {
      await pumpApp(tester, const DictionaryPage());

      await tester.tap(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'カーペット');
      await tester.pump();

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      expect(await savedHistory(), ['カーペット']);
    });

    testWidgets('検索して詳細シートを開いたときに保存され、未入力での閲覧は保存しない', (tester) async {
      final dictionary = WasteDictionary.fromJson({
        'source': 'テスト用の分別早見表',
        'sourceUrl': 'https://example.com/manual',
        'items': [
          {
            'name': 'いす',
            'kanaHead': 'い',
            'category': 'nonBurnable',
            'categoryLabel': 'もえないごみ',
            'note': '',
            'marks': ['star2'],
          },
        ],
      });

      await pumpApp(tester, const DictionaryPage(), dictionary: dictionary);

      // 未入力のまま詳細を開いても履歴には残さない。
      await tester.tap(find.text('いす'));
      await tester.pumpAndSettle();
      expect(await savedHistory(), isNull);
      Navigator.of(tester.element(find.byType(BottomSheet))).pop();
      await tester.pumpAndSettle();

      // 絞り込んでから詳細を開いたときは検索語を残す。
      await tester.enterText(find.byType(TextField), 'いす');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'いす'));
      await tester.pumpAndSettle();

      expect(await savedHistory(), ['いす']);
    });

    testWidgets('該当する品目が無い語や長すぎる貼り付けは履歴に残さない', (tester) async {
      await pumpApp(tester, const DictionaryPage());

      await tester.enterText(find.byType(TextField), 'あるはずのない品目');
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.tap(find.byTooltip('入力を消す'));
      await tester.pumpAndSettle();

      // 「ペット」を含んでいて該当はするが、30文字を超える誤貼り付けのような長文。
      await tester.enterText(
        find.byType(TextField),
        'ペットボトルの出し方についての長いメモ書きを誤って貼り付けた文字列',
      );
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.tap(find.byTooltip('入力を消す'));
      await tester.pumpAndSettle();

      expect(find.byType(InputChip), findsNothing);
      expect(await savedHistory(), isNull);
    });

    testWidgets('チップを押すとキーボードを開かずに再検索でき、履歴の先頭へ移る', (tester) async {
      final firstCondition = keepParenthesesTogether(
        SortingChange.plastic2026.conditions.first,
      );
      await pumpApp(
        tester,
        const DictionaryPage(),
        today: DateTime(2026, 10, 1),
        preferences: {
          historyKey: <String>['ペット', 'たんす'],
        },
      );

      expect(visibleChips(tester), ['ペット', 'たんす']);
      expect(find.text(firstCondition), findsOneWidget);

      // チップの「たんす」を押す（一覧にも「たんす」があるので InputChip 側を狙う）。
      await tester.tap(find.widgetWithText(InputChip, 'たんす'));
      await tester.pumpAndSettle();

      // 絞り込まれ、知らせは畳まれ、検索欄にフォーカスは当たらない（キーボード不要）。
      expect(find.text('たんす'), findsWidgets);
      expect(find.text('ペットボトル'), findsNothing);
      expect(find.text(firstCondition), findsNothing);
      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.focusNode?.hasFocus, isFalse);

      // 入力を消すと、使った「たんす」が先頭に来ている。
      await tester.tap(find.byTooltip('入力を消す'));
      await tester.pumpAndSettle();
      expect(visibleChips(tester), ['たんす', 'ペット']);
    });

    testWidgets('個別削除ボタンでその履歴だけを消せ、すべて消すと帯も消える', (tester) async {
      await pumpApp(
        tester,
        const DictionaryPage(),
        preferences: {
          historyKey: <String>['ペット', 'たんす'],
        },
      );

      await tester.tap(find.byTooltip('「ペット」を履歴から消す'));
      await tester.pumpAndSettle();

      // 再検索は発火せず、一覧は全件のまま「ペット」だけが履歴から消える。
      expect(visibleChips(tester), ['たんす']);
      expect(find.text('ペットボトル'), findsOneWidget);
      expect(await savedHistory(), ['たんす']);

      await tester.tap(find.byTooltip('「たんす」を履歴から消す'));
      await tester.pumpAndSettle();

      expect(find.byType(InputChip), findsNothing);
      expect(find.byIcon(Icons.history), findsNothing);
      expect(await savedHistory(), isNull);
    });

    testWidgets('10件を超えると古い履歴から自動で消える', (tester) async {
      final manyItems = WasteDictionary.fromJson({
        'source': 'テスト用の分別早見表',
        'sourceUrl': '',
        'items': [
          for (var i = 1; i <= 12; i++)
            {
              'name': 'テスト品目$i',
              'kanaHead': 'て',
              'category': 'burnable',
              'categoryLabel': 'もえるごみ',
              'note': '',
            },
        ],
      });

      await pumpApp(tester, const DictionaryPage(), dictionary: manyItems);

      for (var i = 1; i <= 12; i++) {
        await tester.enterText(find.byType(TextField), 'テスト品目$i');
        await tester.pump();
        await tester.tap(find.byTooltip('入力を消す'));
        await tester.pumpAndSettle();
      }

      final chips = visibleChips(tester);
      expect(chips, hasLength(10));
      expect(chips.first, 'テスト品目12');
      expect(chips.last, 'テスト品目3');
      expect(chips, isNot(contains('テスト品目1')));
      expect(chips, isNot(contains('テスト品目2')));
    });
  });
}
