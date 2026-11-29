import 'package:flutter_shimmer_effects/flutter_shimmer_effects.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shimmer_effects_example/main.dart';

void main() {
  testWidgets('gallery controls pause and restart all three shimmers', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('ShimmerController'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final shimmers = tester
        .stateList<ShimmerState>(find.byType(Shimmer))
        .toList();
    expect(shimmers, hasLength(3));
    expect(shimmers.every((shimmer) => shimmer.isAnimating), isTrue);

    await tester.tap(find.text('Stop'));
    await tester.pump();
    final paused = shimmers.map((shimmer) => shimmer.value).toList();
    expect(shimmers.every((shimmer) => !shimmer.isAnimating), isTrue);
    await tester.pump(const Duration(milliseconds: 200));
    expect(shimmers.map((shimmer) => shimmer.value), orderedEquals(paused));

    await tester.tap(find.text('Start'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    for (var i = 0; i < shimmers.length; i++) {
      expect(shimmers[i].isAnimating, isTrue);
      expect(shimmers[i].value, isNot(paused[i]));
    }

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Shimmer Examples'), findsOneWidget);
  });
}
