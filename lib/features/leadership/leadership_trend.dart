import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/devotional_motion.dart';
import 'leadership_models.dart';

enum TrendMetric {
  submissions('Entries', 'Submitted records'),
  chanting('Chanting', 'Recorded rounds'),
  reading('Reading', 'Reading minutes'),
  hearing('Hearing', 'Recorded hearing minutes');
  const TrendMetric(this.label, this.description);
  final String label, description;
  int? value(TrendDay point) => switch(this) {
    TrendMetric.submissions => point.submitted,
    TrendMetric.chanting => point.rounds,
    TrendMetric.reading => point.readingMinutes,
    TrendMetric.hearing => point.hearingMinutes,
  };
}

class LeadershipTrend extends StatefulWidget {
  const LeadershipTrend({super.key, required this.points, this.individual = false});
  final List<TrendDay> points;
  final bool individual;
  @override
  State<LeadershipTrend> createState() => _LeadershipTrendState();
}

class _LeadershipTrendState extends State<LeadershipTrend> {
  TrendMetric metric = TrendMetric.submissions;

  @override
  Widget build(BuildContext context) {
    final values = widget.points.map(metric.value).whereType<int>();
    final maximum = values.fold<int>(1, (max, n) => n > max ? n : max);
    final p = context.palette;
    return Card(margin: EdgeInsets.zero, child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.individual ? 'Individual practice trends' : 'Group practice trends',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for(final option in TrendMetric.values) ChoiceChip(
            label: Text(option.label), selected: option == metric,
            onSelected: (_) => setState(() => metric = option),
          ),
        ]),
        const SizedBox(height: 12),
        Text(metric.description, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        if (values.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 14),
            child: Text('No recorded values for this period.'))
        else SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for(final day in widget.points)
              _TrendBar(key: ValueKey(day.day + metric.name), day: day.day,
                value: metric.value(day), maximum: maximum, color: p.primary,
                label: metric.description),
          ]),
        ),
        const SizedBox(height: 10),
        Text(widget.individual
          ? 'Up to the last 30 days of the selected period. Reading bars cover submitted days only. A dash means no recorded value.'
          : 'Scroll to see each day. A dash means no recorded value; no missing entry is treated as missed spiritual practice.',
          style: Theme.of(context).textTheme.bodySmall),
      ]),
    ));
  }
}

class _TrendBar extends StatelessWidget {
  const _TrendBar({super.key, required this.day, required this.value,
    required this.maximum, required this.color, required this.label});
  final String day, label;
  final int? value;
  final int maximum;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final v = value;
    final date = DateTime.parse(day);
    final ratio = v == null ? 0.0 : (v / maximum).clamp(0.0, 1.0).toDouble();
    return Semantics(
      label: '${DateFormat('d MMMM').format(date)}, $label: ${v ?? 'not recorded'}',
      excludeSemantics: true,
      child: SizedBox(width: 66, child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(v?.toString() ?? '—', style: const TextStyle(fontWeight: FontWeight.w700),
          textAlign: TextAlign.center),
        const SizedBox(height: 4),
        SizedBox(height: 92, child: Align(alignment: Alignment.bottomCenter,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: ratio),
            duration: devotionalMotionDuration(context, milliseconds: 300),
            curve: Curves.easeOutCubic,
            builder: (_, progress, __) => Container(
              width: 22, height: v == null ? 2 : progress * 88 + 2,
              decoration: BoxDecoration(color: v == null ? context.palette.primarySoft : color,
                borderRadius: BorderRadius.circular(6)),
            ),
          ),
        )),
        const SizedBox(height: 6),
        Text(DateFormat('d MMM').format(date), textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall),
      ])),
    );
  }
}
