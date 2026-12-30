part of '../performance_analytics_screen.dart';

class _PerformanceTrendPainter extends CustomPainter {
  final List<double> scores;
  final List<double?> accuracies;
  final TestKoshColors colors;

  _PerformanceTrendPainter(this.scores, this.accuracies, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    if (scores.isEmpty) return;

    const leftPadding = 30.0;
    const bottomPadding = 20.0;
    const topPadding = 10.0;
    const rightPadding = 10.0;

    final chartWidth = size.width - leftPadding - rightPadding;
    final chartHeight = size.height - topPadding - bottomPadding;

    final gridPaint = Paint()
      ..color = colors.textMuted.withValues(alpha: 0.18)
      ..strokeWidth = 1;

    final scorePaint = Paint()
      ..color = colors.primary
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final accuracyPaint = Paint()
      ..color = colors.accent
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final scorePointPaint = Paint()
      ..color = colors.primary
      ..style = PaintingStyle.fill;

    final accuracyPointPaint = Paint()
      ..color = colors.accent
      ..style = PaintingStyle.fill;

    // 0%, 25%, 50%, 75%, 100% की Grid Lines
    for (int i = 0; i <= 4; i++) {
      final y = topPadding + chartHeight * i / 4;
      canvas.drawLine(
        Offset(leftPadding, y),
        Offset(size.width - rightPadding, y),
        gridPaint,
      );

      final label = TextPainter(
        text: TextSpan(
          text: '${100 - (i * 25)}',
          style: TextStyle(color: colors.textMuted, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      );
      label.layout();
      label.paint(canvas, Offset(0, y - 6));
    }

    // किसी एक Data Series को Chart पर Draw करें
    void drawSeries(
      List<double?> values,
      Paint linePaint,
      Paint pointPaint,
    ) {
      final points = <Offset?>[];

      for (int i = 0; i < values.length; i++) {
        final value = values[i];
        if (value == null) {
          points.add(null);
          continue;
        }

        final x = values.length == 1
            ? leftPadding + chartWidth / 2
            : leftPadding + chartWidth * i / (values.length - 1);
        final boundedValue = value.clamp(0.0, 100.0).toDouble();
        final y = topPadding + chartHeight * (1 - boundedValue / 100);
        points.add(Offset(x, y));
      }

      // Null Accuracy वाले Tests पर Line को जोड़ने के बजाय Break रखें
      Offset? previous;
      for (final point in points) {
        if (point == null) {
          previous = null;
          continue;
        }
        if (previous != null) {
          canvas.drawLine(previous, point, linePaint);
        }
        canvas.drawCircle(point, 3.5, pointPaint);
        previous = point;
      }
    }

    drawSeries(
      scores.map<double?>((value) => value).toList(),
      scorePaint,
      scorePointPaint,
    );
    drawSeries(accuracies, accuracyPaint, accuracyPointPaint);
  }

  @override
  bool shouldRepaint(covariant _PerformanceTrendPainter oldDelegate) {
    return oldDelegate.scores != scores ||
        oldDelegate.accuracies != accuracies;
  }
}

// Chart में Score और Accuracy की पहचान के लिए Legend
class _TrendLegend extends StatelessWidget {
  final Color color;
  final String label;

  const _TrendLegend({
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 3,
          color: color,
        ),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(fontSize: 12)),
      ],
    );
  }
}