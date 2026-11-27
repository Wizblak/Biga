import 'package:material_ui/material_ui.dart';

/// Nonlinear font scaling, the way Android 14 does it: body text follows the
/// phone's setting fully (up to 200%), while large headings grow less, so a
/// 44sp title at 200% becomes about 62sp instead of 88sp.
class BigaTextScaler extends TextScaler {
  const BigaTextScaler(this.factor);

  /// The phone's linear factor (1.0 = 100%), capped at 2.0.
  final double factor;

  /// Reads the factor of the platform scaler at body size (14sp), then caps it.
  factory BigaTextScaler.from(TextScaler platform) {
    if (platform is BigaTextScaler) return platform;
    final f = (platform.scale(14) / 14).clamp(1.0, 2.0);
    return BigaTextScaler(f.toDouble());
  }

  /// Share of the extra size a font of [fontSize] receives: all of it up to
  /// 16sp, tapering to 40% at 40sp and above.
  static double weightFor(double fontSize) {
    if (fontSize <= 16) return 1;
    if (fontSize >= 40) return 0.4;
    return 1 - (fontSize - 16) / 24 * 0.6;
  }

  @override
  double scale(double fontSize) => fontSize * (1 + (factor - 1) * weightFor(fontSize));

  @override
  double get textScaleFactor => factor;

  @override
  TextScaler clamp({double minScaleFactor = 0, double maxScaleFactor = double.infinity}) =>
      BigaTextScaler(factor.clamp(minScaleFactor, maxScaleFactor).toDouble());

  @override
  bool operator ==(Object other) => other is BigaTextScaler && other.factor == factor;

  @override
  int get hashCode => factor.hashCode;
}
