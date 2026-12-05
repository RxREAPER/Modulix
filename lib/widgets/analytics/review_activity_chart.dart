import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../theme/tasks_theme.dart';

/// Seven study-day completion counts. A selected column exposes its exact date.
class ReviewActivityChart extends StatefulWidget {
  final List<int> counts;
  final DateTime today;
  const ReviewActivityChart(
      {super.key, required this.counts, required this.today});

  @override
  State<ReviewActivityChart> createState() => _ReviewActivityChartState();
}

class _ReviewActivityChartState extends State<ReviewActivityChart> {
  int? selected;
  @override
  Widget build(BuildContext context) {
    final peak = widget.counts.fold<int>(1, (a, b) => b > a ? b : a);
    final index = selected != null && selected! < widget.counts.length
        ? selected!
        : widget.counts.length - 1;
    if (index < 0) return const SizedBox.shrink();
    final date =
        widget.today.subtract(Duration(days: widget.counts.length - 1 - index));
    final count = widget.counts[index];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 14, runSpacing: 4, children: [
        Text(DateFormat('EEE, d MMM').format(date),
            style: TasksTheme.bodySmall),
        Text('$count completed',
            style: TasksTheme.bodySmall.copyWith(
                fontWeight: FontWeight.w700, color: TasksTheme.textPrimary)),
      ]),
      const SizedBox(height: 14),
      SizedBox(
          height: 104 +
              36 *
                  (MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0) -
                      1),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < widget.counts.length; i++)
              Expanded(
                  child: Semantics(
                button: true,
                selected: i == index,
                label:
                    '${DateFormat('EEE d MMM').format(widget.today.subtract(Duration(days: widget.counts.length - 1 - i)))}: ${widget.counts[i]} completed',
                child: InkWell(
                  key: ValueKey('activity-day-$i'),
                  onTap: () => setState(() => selected = i),
                  borderRadius: BorderRadius.circular(12),
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text('${widget.counts[i]}',
                            style: TasksTheme.bodySmall.copyWith(
                                fontSize: 10, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 5),
                        AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            height: widget.counts[i] == 0
                                ? 5
                                : 10 + 52 * widget.counts[i] / peak,
                            width: 22,
                            decoration: BoxDecoration(
                                color: widget.counts[i] == 0
                                    ? TasksTheme.border
                                    : TasksTheme.accent.withValues(
                                        alpha: i == index ? 1 : .48),
                                borderRadius: BorderRadius.circular(7))),
                        const SizedBox(height: 7),
                        FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                                i == widget.counts.length - 1
                                    ? 'Now'
                                    : DateFormat('EE')
                                        .format(widget.today.subtract(Duration(
                                            days:
                                                widget.counts.length - 1 - i)))
                                        .substring(0, 2),
                                style: TasksTheme.bodySmall.copyWith(
                                    fontSize: 10,
                                    fontWeight: i == index
                                        ? FontWeight.w800
                                        : FontWeight.w500))),
                      ]),
                ),
              )),
          ])),
    ]);
  }
}
