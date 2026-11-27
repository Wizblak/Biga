import 'package:biga/core/motion.dart';
import 'package:biga/core/theme.dart';
import 'package:biga/ui/widgets/common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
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
