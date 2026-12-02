import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/app/motion.dart';

void main() {
  Future<BuildContext> contextWith(
    WidgetTester tester, {
    required bool disableAnimations,
  }) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox();
          },
        ),
      ),
    );
    return ctx;
  }

  const long = Duration(milliseconds: 400);
  const short = Duration(milliseconds: 100);

  testWidgets('motion on by default', (tester) async {
    final ctx = await contextWith(tester, disableAnimations: false);
    expect(motionEnabled(ctx), isTrue);
    expect(motion(ctx, long), long);
    expect(fade(ctx, long), long);
  });

  testWidgets('disableAnimations: no movement, fades capped at 150 ms', (
    tester,
  ) async {
    final ctx = await contextWith(tester, disableAnimations: true);
    expect(motionEnabled(ctx), isFalse);
    expect(motion(ctx, long), Duration.zero);
    expect(fade(ctx, long), const Duration(milliseconds: 150));
    expect(fade(ctx, short), short);
  });
}
