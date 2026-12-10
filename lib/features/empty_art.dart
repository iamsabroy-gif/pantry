import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

/// Small line drawings for empty states that draw themselves once.
///
/// Each drawing is a list of strokes in a unit square (0..1). The strokes are
/// drawn one after the other along their length in [_drawDuration], then stay.
/// They never repeat, and with reduced motion (`MediaQuery.disableAnimations`)
/// they appear complete at once. They are decoration: screen readers skip
/// them; the text next to them carries the meaning.
const _drawDuration = Duration(milliseconds: 400);

/// Check mark in a soft circle, for "All caught up" on Today.
class AllGoodCheck extends StatelessWidget {
  const AllGoodCheck({super.key, required this.color, this.size = 40});

  final Color color;
  final double size;

  static final _check = <Path>[
    Path()
      ..moveTo(0.29, 0.52)
      ..lineTo(0.44, 0.66)
      ..lineTo(0.72, 0.36),
  ];

  @override
  Widget build(BuildContext context) => _DrawOn(
    size: size,
    color: color,
    strokeWidth: 0.09,
    background: color.withValues(alpha: 0.14),
    strokes: _check,
  );
}

/// Empty calendar page, for a month with no data on Monthly stats.
class EmptyMonthArt extends StatelessWidget {
  const EmptyMonthArt({super.key, required this.color, this.size = 96});

  final Color color;
  final double size;

  static final _calendar = <Path>[
    // Page.
    Path()..addRRect(
      RRect.fromLTRBR(0.16, 0.22, 0.84, 0.86, const Radius.circular(0.08)),
    ),
    // Binding rings.
    Path()
      ..moveTo(0.36, 0.14)
      ..lineTo(0.36, 0.30),
    Path()
      ..moveTo(0.64, 0.14)
      ..lineTo(0.64, 0.30),
    // Header line.
    Path()
      ..moveTo(0.16, 0.40)
      ..lineTo(0.84, 0.40),
    // An empty row: nothing recorded.
    Path()
      ..moveTo(0.34, 0.63)
      ..lineTo(0.66, 0.63),
  ];

  @override
  Widget build(BuildContext context) =>
      _DrawOn(size: size, color: color, strokeWidth: 0.045, strokes: _calendar);
}

class _DrawOn extends StatefulWidget {
  const _DrawOn({
    required this.size,
    required this.color,
    required this.strokeWidth,
    required this.strokes,
    this.background,
  });

  final double size;
  final Color color;

  /// As a share of [size].
  final double strokeWidth;
  final List<Path> strokes;
  final Color? background;

  @override
  State<_DrawOn> createState() => _DrawOnState();
}

class _DrawOnState extends State<_DrawOn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _drawDuration,
  );
  late final Animation<double> _progress = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOutCubic,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(
          painter: _StrokePainter(
            progress: _progress,
            strokes: widget.strokes,
            color: widget.color,
            strokeWidth: widget.strokeWidth,
            background: widget.background,
          ),
        ),
      ),
    );
  }
}

class _StrokePainter extends CustomPainter {
  _StrokePainter({
    required this.progress,
    required this.strokes,
    required this.color,
    required this.strokeWidth,
    required this.background,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final List<Path> strokes;
  final Color color;
  final double strokeWidth;
  final Color? background;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = Matrix4.diagonal3Values(size.width, size.height, 1).storage;
    final bg = background;
    if (bg != null) {
      canvas.drawCircle(
        size.center(Offset.zero),
        size.shortestSide / 2,
        Paint()..color = bg,
      );
    }

    final metrics = <PathMetric>[
      for (final p in strokes) ...p.transform(scale).computeMetrics(),
    ];
    final total = metrics.fold<double>(0, (sum, m) => sum + m.length);
    var remaining = total * progress.value;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * size.shortestSide
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final m in metrics) {
      if (remaining <= 0) break;
      final length = remaining < m.length ? remaining : m.length;
      canvas.drawPath(m.extractPath(0, length), paint);
      remaining -= length;
    }
  }

  @override
  bool shouldRepaint(_StrokePainter old) =>
      old.color != color ||
      old.strokeWidth != strokeWidth ||
      old.background != background ||
      old.strokes != strokes;
}
