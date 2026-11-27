import 'package:flutter/widgets.dart';

/// User-selectable animation intensity.
enum MotionLevel { off, subtle, balanced, expressive }

extension MotionLevelX on MotionLevel {
  String get label => switch (this) {
        MotionLevel.off => 'Off',
        MotionLevel.subtle => 'Subtle',
        MotionLevel.balanced => 'Balanced',
        MotionLevel.expressive => 'Expressive',
      };

  /// Multiplier for decorative motion amplitude (float, parallax, glow).
  double get amplitude => switch (this) {
        MotionLevel.off => 0,
        MotionLevel.subtle => 0.5,
        MotionLevel.balanced => 1,
        MotionLevel.expressive => 1.5,
      };
}

/// Motion tokens. Read with `Motion.of(context)`.
class Motion extends InheritedWidget {
  const Motion({super.key, required this.level, required super.child});

  final MotionLevel level;

  static Motion of(BuildContext context) {
    final m = context.dependOnInheritedWidgetOfExactType<Motion>();
    return m ?? const Motion(level: MotionLevel.balanced, child: SizedBox.shrink());
  }

  /// True when motion is off by setting or by the system's reduce-motion flag.
  static bool reduced(BuildContext context) =>
      of(context).level == MotionLevel.off || MediaQuery.disableAnimationsOf(context);

  static double amplitudeOf(BuildContext context) =>
      reduced(context) ? 0 : of(context).level.amplitude;

  /// Scales a duration; returns zero when motion is reduced.
  static Duration d(BuildContext context, int ms) {
    if (reduced(context)) return Duration.zero;
    final f = switch (of(context).level) {
      MotionLevel.subtle => 0.8,
      MotionLevel.expressive => 1.15,
      _ => 1.0,
    };
    return Duration(milliseconds: (ms * f).round());
  }

  @override
  bool updateShouldNotify(Motion oldWidget) => oldWidget.level != level;
}

abstract final class BigaCurves {
  static const standard = Curves.easeOutCubic;
  static const emphasized = Cubic(0.2, 0.0, 0, 1.0);
  static const spring = Curves.easeOutBack;
  static const elastic = ElasticOutCurve(0.8);
}
