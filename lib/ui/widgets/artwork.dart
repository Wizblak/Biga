import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';

/// Album art with Biga's signature fallback: a warm gold gradient, fine
/// orbit lines and a waveform mark. Fades the real art in when it arrives.
class Artwork extends ConsumerStatefulWidget {
  const Artwork({super.key, required this.song, this.radius = BigaRadii.tile, this.size, this.iconScale = 0.22});

  final Song? song;
  final double radius;
  final double? size;
  final double iconScale;

  @override
  ConsumerState<Artwork> createState() => _ArtworkState();
}

class _ArtworkState extends ConsumerState<Artwork> {
  Uint8List? _bytes;
  String? _key;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(Artwork old) {
    super.didUpdateWidget(old);
    if (old.song?.id != widget.song?.id) _resolve();
  }

  void _resolve() {
    final s = widget.song;
    if (s == null) {
      _bytes = null;
      _key = null;
      return;
    }
    final svc = ref.read(artworkServiceProvider);
    final key = s.albumId.isEmpty ? s.id : s.albumId;
    _key = key;
    if (svc.known(s)) {
      _bytes = svc.peek(s);
      return;
    }
    _bytes = null;
    svc.load(s).then((b) {
      if (mounted && _key == key) setState(() => _bytes = b);
    });
  }

  @override
  Widget build(BuildContext context) {
    final seed = (widget.song?.album ?? widget.song?.title ?? '').hashCode;
    final placeholder = ArtworkPlaceholder(seed: seed, iconScale: widget.iconScale);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    Widget child = placeholder;
    if (_bytes != null) {
      child = Stack(
        fit: StackFit.expand,
        children: [
          placeholder,
          Image.memory(
            _bytes!,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            cacheWidth: widget.size == null ? null : (widget.size! * dpr).round(),
            frameBuilder: (context, img, frame, sync) => AnimatedOpacity(
              opacity: frame == null && !sync ? 0 : 1,
              duration: const Duration(milliseconds: 280),
              child: img,
            ),
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ],
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: SizedBox(width: widget.size, height: widget.size, child: child),
    );
  }
}

class ArtworkPlaceholder extends StatelessWidget {
  const ArtworkPlaceholder({super.key, this.seed = 0, this.iconScale = 0.22});
  final int seed;
  final double iconScale;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final side = c.biggest.shortestSide.isFinite ? c.biggest.shortestSide : 120.0;
        return DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [BigaColors.goldLight, BigaColors.goldMid, BigaColors.goldDark],
              stops: [0, 0.55, 1],
            ),
          ),
          child: CustomPaint(
            painter: _OrbitPainter(seed),
            child: Center(
              child: WaveMark(size: side * iconScale, color: BigaColors.text.withValues(alpha: 0.82)),
            ),
          ),
        );
      },
    );
  }
}

class _OrbitPainter extends CustomPainter {
  _OrbitPainter(this.seed);
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(seed);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, size.shortestSide / 360)
      ..color = BigaColors.text.withValues(alpha: 0.13);
    final s = size.shortestSide;
    for (var i = 0; i < 5; i++) {
      final cx = size.width * (0.35 + r.nextDouble() * 0.45);
      final cy = size.height * (0.25 + r.nextDouble() * 0.5);
      canvas.drawCircle(Offset(cx, cy), s * (0.18 + r.nextDouble() * 0.55), paint);
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter old) => old.seed != seed;
}

/// Biga's waveform mark: five rounded bars, tallest in the middle.
class WaveMark extends StatelessWidget {
  const WaveMark({super.key, required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _WavePainter(color));
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const heights = [0.28, 0.62, 1.0, 0.62, 0.28];
    final w = size.width / 12;
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w;
    for (var i = 0; i < heights.length; i++) {
      final x = size.width * (0.18 + i * 0.16);
      final h = size.height * heights[i] / 2;
      canvas.drawLine(Offset(x, size.height / 2 - h), Offset(x, size.height / 2 + h), paint);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.color != color;
}
