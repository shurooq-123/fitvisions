import '../services/subscription_access.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../services/app_language.dart';

// FV | Convert dates to Oman time
DateTime? omanDate(dynamic stamp) {
  if (stamp is! Timestamp) return null;
  final d = stamp.toDate().toUtc().add(const Duration(hours: 4));
  return DateTime(d.year, d.month, d.day, d.hour, d.minute, d.second);
}

// FV | Calculate the selected date range
DateTimeRange? revenuePeriod(
    String period, DateTime anchor, DateTimeRange? custom) {
  final d = DateUtils.dateOnly(anchor);
  final monday = DateTime(d.year, d.month, d.day - d.weekday + 1);
  DateTimeRange range(DateTime start, DateTime end) =>
      DateTimeRange(start: start, end: end);
  return switch (period) {
    'Daily' => range(d, DateTime(d.year, d.month, d.day + 1)),
    'Weekly' =>
      range(monday, DateTime(monday.year, monday.month, monday.day + 7)),
    'Monthly' =>
      range(DateTime(d.year, d.month), DateTime(d.year, d.month + 1)),
    'Annually' => range(DateTime(d.year), DateTime(d.year + 1)),
    'Custom range' when custom != null => range(
        DateUtils.dateOnly(custom.start),
        DateTime(custom.end.year, custom.end.month, custom.end.day + 1)),
    _ => null,
  };
}

class RevenueScreen extends StatefulWidget {
  const RevenueScreen(this.db, {super.key});
  final FirebaseFirestore db;
  @override
  State<RevenueScreen> createState() => _RevenueState();
}

class _RevenueState extends State<RevenueScreen> {
  late final payments = widget.db.collection('payments').snapshots();
  String period = 'All dates', query = '';
  DateTime anchor = omanDate(Timestamp.now())!;
  DateTimeRange? custom;
  // FV | Pick a reporting period
  Future<void> choose(String choice) async {
    final now = omanDate(Timestamp.now())!;
    if (choice == 'Custom range') {
      final picked = await showDateRangePicker(
          context: context,
          firstDate: DateTime(2000),
          lastDate: now,
          initialDateRange: custom);
      if (!mounted || picked == null) return;
      custom = picked;
    } else if (choice != 'All dates') {
      final picked = await showDatePicker(
          context: context,
          firstDate: DateTime(2000),
          lastDate: now,
          initialDate: anchor);
      if (!mounted || picked == null) return;
      anchor = picked;
    }
    setState(() => period = choice);
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final range = revenuePeriod(period, anchor, custom);
    final loc = MaterialLocalizations.of(context);
    return Scaffold(
        appBar: AppBar(title: const AppText('Revenue details')),
        body: SafeArea(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: payments,
                builder: (context, snap) {
                  if (snap.hasError)
                    return const Center(child: AppText('Unavailable'));
                  if (!snap.hasData)
                    return const Center(child: CircularProgressIndicator());
                  final rows = snap.data!.docs.where((doc) {
                    final d = doc.data();
                    // FV | Include eligible demo payments
                    if (!['pending', 'paid', 'demo_active']
                            .contains(d['status']) ||
                        d['amount'] is! num) return false;
                    final date = omanDate(d['createdAt']);
                    if (range != null &&
                        (date == null ||
                            date.isBefore(range.start) ||
                            !date.isBefore(range.end))) return false;
                    return [
                      doc.id,
                      d['email'],
                      d['plan'],
                      d['amount'],
                      d['status'],
                      tr(d['status']),
                      if (date != null) loc.formatMonthYear(date),
                      date
                    ].join(' ').toLowerCase().contains(query);
                  }).toList();
                  int stamp(QueryDocumentSnapshot<Map<String, dynamic>> d) =>
                      (d.data()['createdAt'] as Timestamp?)
                          ?.millisecondsSinceEpoch ??
                      0;
                  rows.sort((a, b) => stamp(b).compareTo(stamp(a)));
                  String month(Map<String, dynamic> d) {
                    final dt = omanDate(d['createdAt']);
                    return dt == null
                        ? tr('Date unavailable')
                        : loc.formatMonthYear(dt);
                  }

                  final sums = <String, num>{};
                  final counts = <String, int>{};
                  for (final row in rows) {
                    final key = month(row.data());
                    sums[key] =
                        (sums[key] ?? 0) + (row.data()['amount'] as num);
                    counts[key] = (counts[key] ?? 0) + 1;
                  }
                  // FV | Sum filtered payments
                  final total = rows.fold<num>(
                      0, (sum, row) => sum + (row.data()['amount'] as num));
                  return ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: rows.length + 1,
                      itemBuilder: (_, i) {
                        if (i == 0)
                          return Column(children: [
                            TextField(
                                decoration: InputDecoration(
                                    prefixIcon: const Icon(Icons.search),
                                    labelText: tr('Search payments')),
                                onChanged: (v) => setState(
                                    () => query = v.trim().toLowerCase())),
                            Wrap(spacing: 6, children: [
                              for (final p in [
                                'All dates',
                                'Daily',
                                'Weekly',
                                'Monthly',
                                'Annually',
                                'Custom range'
                              ])
                                ChoiceChip(
                                    label: AppText(p),
                                    selected: p == period,
                                    onSelected: (_) => choose(p))
                            ]),
                            if (range != null)
                              Text(
                                  '${loc.formatMediumDate(range.start)} – ${loc.formatMediumDate(range.end.subtract(const Duration(seconds: 1)))}'),
                            Text(
                                '${tr("Demo Revenue")} • ${rows.length} • ${total.toStringAsFixed(3)} ${tr("OMR")}',
                                style: Theme.of(context).textTheme.titleMedium),
                            const AppText('Demo subscription • No real charge'),
                            if (rows.isEmpty)
                              const AppText('No matching payments')
                          ]);
                        final row = rows[i - 1];
                        final d = row.data();
                        final time = omanDate(d['createdAt']);
                        final key = month(d);
                        final duration = SubscriptionAccess.planMonths(d);
                        final end = omanDate(d['expiresAt']) ??
                            (time == null || duration == 0
                                ? null
                                : SubscriptionAccess.expiry(time, duration));
                        final first =
                            i == 1 || month(rows[i - 2].data()) != key;
                        return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (first)
                                Padding(
                                    padding:
                                        const EdgeInsets.fromLTRB(6, 22, 6, 8),
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                              '$key • ${counts[key]} ${tr("Subscriptions")}',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium),
                                          Text(
                                              '${sums[key]!.toStringAsFixed(3)} ${tr("OMR")}',
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.bold)),
                                          const SizedBox(height: 8),
                                          TweenAnimationBuilder<double>(
                                              duration: const Duration(
                                                  milliseconds: 480),
                                              tween: Tween(
                                                  begin: 0,
                                                  end: total > 0
                                                      ? (sums[key]! / total)
                                                          .clamp(0.0, 1.0)
                                                      : 0.0),
                                              builder: (_, v, __) =>
                                                  LinearProgressIndicator(
                                                      value: v,
                                                      minHeight: 6,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              6)))
                                        ])),
                              Card(
                                  child: ListTile(
                                      title: Text(
                                          '${tr(d["plan"] ?? "—")} • ${(d["amount"] as num).toStringAsFixed(3)} ${tr("OMR")}'),
                                      subtitle: SelectableText([
                                        d['email'] ?? '—',
                                        if (time != null)
                                          '${tr("Subscribed on")} • ${loc.formatFullDate(time)} • ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(time), alwaysUse24HourFormat: true)} (${tr("Oman time")})',
                                        if (duration > 0)
                                          '${tr("Duration")} • $duration ${tr("months")}',
                                        if (end != null)
                                          '${tr("Expires")} • ${loc.formatShortDate(end)}',
                                        tr(d['status']),
                                        '${tr("ID")}: ${row.id}'
                                      ].join('\n'))))
                            ]);
                      });
                })));
  }
}
