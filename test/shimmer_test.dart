import 'package:flutter_shimmer_effects/flutter_shimmer_effects.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _period = Duration(milliseconds: 100);

class _RecordingTransform extends GradientTransform {
  const _RecordingTransform(this.onPaint);

  final ValueChanged<Rect> onPaint;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    onPaint(bounds);
    return null;
  }
}

Widget _shimmer({
  bool reduced = false,
  bool respectReducedMotion = true,
  bool enabled = true,
  bool bounce = false,
  int loop = 0,
  Duration period = _period,
  ShimmerController? controller,
  VoidCallback? onComplete,
}) {
  return MediaQuery(
    data: MediaQueryData(disableAnimations: reduced),
    child: Shimmer.fromColors(
      baseColor: Colors.red,
      highlightColor: Colors.yellow,
      enabled: enabled,
      bounce: bounce,
      loop: loop,
      period: period,
      controller: controller,
      respectReducedMotion: respectReducedMotion,
      onAnimationComplete: onComplete,
      child: const SizedBox(width: 100, height: 100),
    ),
  );
}

ShimmerState _state(WidgetTester tester) => tester.state(find.byType(Shimmer));

void main() {
  testWidgets(
    'changing period on the final frame delivers one callback safely',
    (tester) async {
      var completions = 0;
      var period = _period;
      late StateSetter rebuild;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return _shimmer(
              loop: 1,
              period: period,
              onComplete: () => setState(() => completions++),
            );
          },
        ),
      );
      await tester.pump(_period);
      rebuild(() => period = _period * 2);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 5));
      expect(completions, 1);
      expect(_state(tester).isAnimating, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pump(period);
      expect(completions, 1);
    },
  );

  testWidgets(
    'a finite shimmer that opts out keeps its period under a system motion request',
    (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      var completions = 0;
      await tester.pumpWidget(
        _shimmer(
          loop: 1,
          reduced: true,
          respectReducedMotion: false,
          onComplete: () => completions++,
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(_state(tester).value, closeTo(0.5, 0.01));
      expect(completions, 0);
      await tester.pump(const Duration(milliseconds: 51));
      expect(completions, 1);
    },
  );

  testWidgets('paints the requested static position until motion resumes', (
    tester,
  ) async {
    final painted = <Rect>[];
    final gradient = LinearGradient(
      colors: const [Colors.red, Colors.yellow],
      transform: _RecordingTransform(painted.add),
    );
    Future<void> show(double position, {required bool reduced}) =>
        tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: Center(
              child: Shimmer(
                gradient: gradient,
                staticPercent: position,
                period: _period,
                child: const SizedBox(
                  width: 100,
                  height: 20,
                  child: ColoredBox(color: Colors.white),
                ),
              ),
            ),
          ),
        );

    await show(0.25, reduced: true);
    expect(painted.last, const Rect.fromLTWH(-125, 0, 300, 20));
    final frames = painted.length;
    await tester.pump(const Duration(milliseconds: 73));
    expect(painted, hasLength(frames));
    expect(_state(tester).isAnimating, isFalse);
    await show(0.75, reduced: true);
    expect(painted.last, const Rect.fromLTWH(25, 0, 300, 20));
    await show(0.75, reduced: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(painted.last.left, closeTo(-50, 0.01));
    expect(_state(tester).isAnimating, isTrue);
  });

  testWidgets('switches a running repeat to a finite loop budget', (
    tester,
  ) async {
    var completions = 0;
    await tester.pumpWidget(_shimmer());
    await tester.pump(const Duration(milliseconds: 40));
    expect(_state(tester).value, closeTo(0.4, 0.01));

    await tester.pumpWidget(_shimmer(loop: 2, onComplete: () => completions++));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 61));
    expect(completions, 0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 101));
    expect(completions, 1);
    expect(_state(tester).isAnimating, isFalse);
    await tester.pumpWidget(_shimmer(loop: 2, onComplete: () => completions++));
    await tester.pump(_period);
    expect(completions, 1);
    expect(_state(tester).isAnimating, isFalse);
  });

  testWidgets('updates the period and bounce direction of an active repeat', (
    tester,
  ) async {
    await tester.pumpWidget(_shimmer());
    await tester.pump(const Duration(milliseconds: 25));
    await tester.pumpWidget(_shimmer(period: _period * 2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(_state(tester).value, closeTo(0.5, 0.01));

    await tester.pumpWidget(_shimmer(bounce: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 51));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 25));
    expect(_state(tester).value, closeTo(0.75, 0.01));
    await tester.pumpWidget(_shimmer());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    expect(_state(tester).value, closeTo(0.85, 0.01));
  });

  testWidgets(
    'manual restart respects all motion controls and keeps repeating',
    (tester) async {
      final controller = ShimmerController(isAnimating: false);
      addTearDown(controller.dispose);
      await tester.pumpWidget(_shimmer(controller: controller));
      final state = _state(tester);
      state.start();
      expect(state.isAnimating, isFalse);
      await tester.pumpWidget(_shimmer(enabled: false));
      state.start();
      expect(state.isAnimating, isFalse);
      await tester.pumpWidget(_shimmer(reduced: true));
      state.start();
      expect(state.isAnimating, isFalse);
      await tester.pumpWidget(
        _shimmer(reduced: true, respectReducedMotion: false),
      );
      state.start();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 125));
      expect(state.isAnimating, isTrue);
      expect(state.value, closeTo(0.25, 0.01));
    },
  );

  testWidgets('reset leaves a bouncing shimmer at the beginning', (
    tester,
  ) async {
    await tester.pumpWidget(_shimmer(bounce: true));
    await tester.pump(const Duration(milliseconds: 40));
    final state = _state(tester);
    state.reset();
    expect(state.isAnimating, isFalse);
    expect(state.value, 0);
    await tester.pumpWidget(_shimmer(bounce: true));
    await tester.pump(_period);
    expect(state.value, 0);
    expect(state.isAnimating, isFalse);
    state.start();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 25));
    expect(state.value, closeTo(0.25, 0.01));
  });

  testWidgets(
    'only the attached controller governs the remaining finite loops',
    (tester) async {
      final first = ShimmerController();
      final next = ShimmerController(isAnimating: false);
      addTearDown(first.dispose);
      addTearDown(next.dispose);
      var completions = 0;
      await tester.pumpWidget(
        _shimmer(loop: 2, controller: first, onComplete: () => completions++),
      );
      final state = _state(tester);
      await tester.pump(const Duration(milliseconds: 101));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      await tester.pumpWidget(
        _shimmer(loop: 2, controller: next, onComplete: () => completions++),
      );
      final paused = state.value;
      first.stop();
      first.start();
      await tester.pump(_period * 2);
      expect(state.value, paused);
      expect(state.isAnimating, isFalse);
      next.start();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 61));
      expect(completions, 1);
      expect(state.isAnimating, isFalse);
      await tester.pumpWidget(const SizedBox());
      expect(first.isDisposed, isFalse);
      expect(next.isDisposed, isFalse);
    },
  );
}
