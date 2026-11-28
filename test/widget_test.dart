import 'package:biga/core/motion.dart';
import 'package:biga/core/theme.dart';
import 'package:biga/data/artwork.dart';
import 'package:biga/ui/widgets/common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('fallback lock-screen cover renders as a square PNG', (tester) async {
    final png = (await tester.runAsync(() => renderFallbackArt(size: 128)))!;
    expect(png.sublist(1, 4), [0x50, 0x4E, 0x47]); // "PNG"
    // Width and height live in the IHDR chunk, big-endian, at bytes 16-23.
    int be(int o) => (png[o] << 24) | (png[o + 1] << 16) | (png[o + 2] << 8) | png[o + 3];
    expect(be(16), 128);
    expect(be(20), 128);
  });

  for (final (amoled, light) in [(false, false), (true, false), (false, true)]) {
    testWidgets('theme renders an empty state (amoled: $amoled, light: $light)', (tester) async {
      final theme = buildBigaTheme(
        accent: const Color(0xFFDE9F98),
        amoled: amoled,
        textScale: 1.1,
        brightness: light ? Brightness.light : Brightness.dark,
      );
      await tester.pumpWidget(
        Motion(
          level: MotionLevel.off,
          child: MaterialApp(
            theme: theme,
            home: const Scaffold(
              body: EmptyState(title: 'Your library is quiet.', message: 'Add music to begin.'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Your library is quiet.'), findsOneWidget);
      expect(theme.scaffoldBackgroundColor, amoled ? const Color(0xFF000000) : BigaColors.background);
      expect(theme.brightness, light ? Brightness.light : Brightness.dark);
      // Text must contrast with the background in both modes.
      expect((BigaColors.text.computeLuminance() - BigaColors.background.computeLuminance()).abs(), greaterThan(0.7));
    });
  }
}
