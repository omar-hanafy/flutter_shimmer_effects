import 'dart:ui' as ui;

// Exercise apps that still use the SDK Material theme on current Flutter.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as sdk_material show Theme, ThemeData;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_shimmer_effects/flutter_shimmer_effects.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('ShimmerLoading', () {
    testWidgets('uses the nearest SDK or standalone Material theme', (
      tester,
    ) async {
      const loading = ShimmerLoading(
        isLoading: true,
        placeholder: SizedBox(),
        child: SizedBox(),
      );
      Future<Color> baseColor(Widget subtree) async {
        await tester.pumpWidget(
          Directionality(textDirection: TextDirection.ltr, child: subtree),
        );
        final gradient =
            tester.widget<Shimmer>(find.byType(Shimmer)).gradient
                as LinearGradient;
        return gradient.colors.first;
      }

      expect(
        await baseColor(
          sdk_material.Theme(
            data: sdk_material.ThemeData.dark(),
            child: loading,
          ),
        ),
        Colors.grey.shade800,
      );
      expect(
        await baseColor(
          sdk_material.Theme(
            data: sdk_material.ThemeData.dark(),
            child: Theme(data: ThemeData.light(), child: loading),
          ),
        ),
        Colors.grey.shade300,
      );
      expect(
        await baseColor(
          Theme(
            data: ThemeData.dark(),
            child: sdk_material.Theme(
              data: sdk_material.ThemeData.light(),
              child: loading,
            ),
          ),
        ),
        Colors.grey.shade300,
      );
    });

    Widget loading({
      required bool isLoading,
      required bool reduced,
      required Widget child,
      bool respectReducedMotion = true,
      bool fade = true,
    }) {
      return Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: ShimmerLoading(
            isLoading: isLoading,
            respectReducedMotion: respectReducedMotion,
            fadeTransition: fade,
            fadeDuration: const Duration(seconds: 2),
            placeholder: const Text('Placeholder'),
            child: child,
          ),
        ),
      );
    }

    testWidgets(
      'reduced motion settles an in-flight fade and retains content state',
      (tester) async {
        final child = StatefulBuilder(
          builder: (context, setState) => const Text('Content'),
        );
        await tester.pumpWidget(
          loading(isLoading: true, reduced: false, child: child),
        );
        await tester.pumpWidget(
          loading(isLoading: false, reduced: false, child: child),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Placeholder'), findsOneWidget);
        final contentState = tester.state(find.byType(StatefulBuilder));

        await tester.pumpWidget(
          loading(isLoading: false, reduced: true, child: child),
        );
        expect(find.text('Placeholder'), findsNothing);
        expect(tester.state(find.byType(StatefulBuilder)), same(contentState));
        await tester.pumpWidget(
          loading(isLoading: false, reduced: false, child: child),
        );
        expect(find.text('Placeholder'), findsNothing);
        expect(tester.state(find.byType(StatefulBuilder)), same(contentState));

        await tester.pumpWidget(
          loading(isLoading: true, reduced: true, child: child),
        );
        expect(find.text('Content'), findsNothing);
        await tester.pumpWidget(
          loading(isLoading: false, reduced: true, child: child),
        );
        expect(find.text('Placeholder'), findsNothing);
        expect(find.text('Content'), findsOneWidget);
      },
    );

    testWidgets('motion changes preserve the bounds of settled content', (
      tester,
    ) async {
      final child = SizedBox(key: UniqueKey(), width: 40, height: 20);
      final finder = find.byKey(child.key!);
      await tester.pumpWidget(
        loading(isLoading: false, reduced: false, child: child),
      );
      final bounds = tester.getRect(finder);
      expect(bounds.size, const Size(40, 20));
      await tester.pumpWidget(
        loading(isLoading: false, reduced: true, child: child),
      );
      expect(tester.getRect(finder), bounds);
      await tester.pumpWidget(
        loading(isLoading: false, reduced: true, fade: false, child: child),
      );
      expect(
        tester.getRect(finder),
        tester.getRect(find.byType(ShimmerLoading)),
      );
    });

    testWidgets('disabled fades pass an Expanded child directly to its Row', (
      tester,
    ) async {
      const key = ValueKey('expanded content');
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 120,
              height: 30,
              child: Row(
                children: [
                  SizedBox(width: 20),
                  ShimmerLoading(
                    isLoading: false,
                    fadeTransition: false,
                    placeholder: SizedBox(),
                    child: Expanded(child: SizedBox(key: key, height: 30)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(key)), const Size(100, 30));
    });

    testWidgets('reversing an in-flight fade preserves the painted pixel', (
      tester,
    ) async {
      const key = ValueKey('overlap');
      Future<void> show(bool isLoading) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: RepaintBoundary(
              key: key,
              child: ColoredBox(
                color: const Color(0xff000000),
                child: SizedBox(
                  width: 8,
                  height: 8,
                  child: ShimmerLoading(
                    isLoading: isLoading,
                    fadeDuration: const Duration(seconds: 2),
                    baseColor: const Color(0xffff0000),
                    highlightColor: const Color(0xffff0000),
                    placeholder: const ColoredBox(
                      color: Color(0xffffffff),
                      child: SizedBox.expand(),
                    ),
                    child: const ColoredBox(
                      color: Color(0xff0000ff),
                      child: SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      Future<List<int>?> pixel() => tester.runAsync(() async {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(key),
        );
        final image = await boundary.toImage();
        try {
          final bytes = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          return List.generate(4, (i) => bytes!.getUint8(i));
        } finally {
          image.dispose();
        }
      });

      await show(true);
      await show(false);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final halfway = (await pixel())!;
      expect(halfway[0], inInclusiveRange(1, 254));
      expect(halfway[2], inInclusiveRange(1, 254));
      await show(true);
      expect(await pixel(), halfway);
      await tester.pump(const Duration(seconds: 2));
      expect(await pixel(), [255, 0, 0, 255]);
    });

    testWidgets('the active branch receives taps during a fade reversal', (
      tester,
    ) async {
      String? tapped;
      Widget target(String name) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => tapped = name,
        child: const SizedBox.expand(),
      );
      Future<void> show(bool isLoading) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ShimmerLoading(
            isLoading: isLoading,
            placeholder: target('placeholder'),
            child: target('content'),
          ),
        ),
      );
      await show(true);
      await show(false);
      await tester.pump(const Duration(milliseconds: 100));
      final center = tester.getCenter(find.byType(ShimmerLoading));
      await tester.tapAt(center);
      expect(tapped, 'content');
      await show(true);
      await tester.tapAt(center);
      expect(tapped, 'placeholder');
    });

    testWidgets('rapid loading changes preserve a caller-owned content key', (
      tester,
    ) async {
      final key = GlobalKey();
      final child = StatefulBuilder(
        key: key,
        builder: (context, setState) => const Text('Content'),
      );
      await tester.pumpWidget(
        loading(isLoading: false, reduced: false, child: child),
      );
      final original = key.currentState;
      expect(original, isNotNull);
      await tester.pumpWidget(
        loading(isLoading: true, reduced: false, child: child),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(
        loading(isLoading: false, reduced: false, child: child),
      );
      expect(tester.takeException(), isNull);
      expect(key.currentState, same(original));
      await tester.pump(const Duration(milliseconds: 25));
      await tester.pumpWidget(
        loading(isLoading: true, reduced: false, child: child),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(
        loading(isLoading: false, reduced: false, child: child),
      );
      expect(key.currentState, same(original));
      await tester.pumpWidget(
        loading(isLoading: false, reduced: true, child: child),
      );
      expect(key.currentState, same(original));
      expect(find.text('Placeholder'), findsNothing);
    });

    testWidgets('opting out keeps the cross-fade under reduced motion', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      Future<void> show(bool isLoading) => tester.pumpWidget(
        loading(
          isLoading: isLoading,
          reduced: true,
          respectReducedMotion: false,
          child: const Text('Content'),
        ),
      );
      await show(true);
      await show(false);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Placeholder'), findsOneWidget);
      expect(find.text('Content'), findsOneWidget);
      final fade = tester.widget<FadeTransition>(
        find.ancestor(
          of: find.text('Content'),
          matching: find.byType(FadeTransition),
        ),
      );
      expect(fade.opacity.value, closeTo(0.5, 0.01));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Placeholder'), findsNothing);
    });

    testWidgets('uses default light colors in light mode', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: const ShimmerLoading(
            isLoading: true,
            placeholder: SizedBox(width: 100, height: 100),
            child: SizedBox(),
          ),
        ),
      );

      final shimmerFinder = find.byType(Shimmer);
      expect(shimmerFinder, findsOneWidget);

      final shimmer = tester.widget<Shimmer>(shimmerFinder);
      final gradient = shimmer.gradient as LinearGradient;

      // Default Light: Base grey[300], Highlight grey[100]
      expect(gradient.colors[0], Colors.grey.shade300); // base
      expect(gradient.colors[2], Colors.grey.shade100); // highlight
    });

    testWidgets('uses default dark colors in dark mode', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: const ShimmerLoading(
            isLoading: true,
            placeholder: SizedBox(width: 100, height: 100),
            child: SizedBox(),
          ),
        ),
      );

      final shimmerFinder = find.byType(Shimmer);
      expect(shimmerFinder, findsOneWidget);

      final shimmer = tester.widget<Shimmer>(shimmerFinder);
      final gradient = shimmer.gradient as LinearGradient;

      // Default Dark: Base grey[800], Highlight grey[700]
      expect(gradient.colors[0], Colors.grey.shade800); // base
      expect(gradient.colors[2], Colors.grey.shade700); // highlight
    });

    testWidgets('respects user provided colors regardless of theme', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: const ShimmerLoading(
            isLoading: true,
            baseColor: Colors.red,
            highlightColor: Colors.blue,
            placeholder: SizedBox(width: 100, height: 100),
            child: SizedBox(),
          ),
        ),
      );

      final shimmerFinder = find.byType(Shimmer);
      final shimmer = tester.widget<Shimmer>(shimmerFinder);
      final gradient = shimmer.gradient as LinearGradient;

      expect(gradient.colors[0], Colors.red);
      expect(gradient.colors[2], Colors.blue);
    });
  });
}
