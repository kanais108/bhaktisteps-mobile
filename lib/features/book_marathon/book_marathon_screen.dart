import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/services/api_service.dart';

class BookMarathonScreen extends ConsumerStatefulWidget {
  const BookMarathonScreen({super.key});
  @override
  ConsumerState<BookMarathonScreen> createState() => _BookMarathonScreenState();
}

class _BookMarathonScreenState extends ConsumerState<BookMarathonScreen> {
  static const root = '/book-distribution/campaigns';
  final quantity = TextEditingController();
  final notes = TextEditingController();
  List<Map<String, dynamic>> campaigns = [];
  Map<String, dynamic>? overview;
  Map<String, dynamic>? report;
  String? campaignId, bookId, groupId, reportGroup;
  String date = '';
  bool busy = false;
  String? error;
  String? success;

  List<Map<String, dynamic>> rows(dynamic value) =>
      (value as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  String day(dynamic value) => value.toString().split('T').first;
  String fmt(DateTime value) => value.toIso8601String().split('T').first;
  String get today => fmt(DateTime.now().toUtc());
  String get path => '$root/$campaignId';
  Map<String, dynamic> get campaign => Map<String, dynamic>.from(overview!['campaign'] as Map);
  List<Map<String, dynamic>> get books => rows(overview?['books']);
  List<Map<String, dynamic>> get groups => rows(overview?['ownGroups']);
  List<Map<String, dynamic>> get entries => rows(overview?['entries']);
  List<Map<String, dynamic>> get reportGroups => rows(overview?['reportGroups']);
  bool get canReportAll => overview?['canReportAll'] == true;

  @override
  void initState() {
    super.initState();
    _run(_loadCampaigns);
  }

  @override
  void dispose() {
    quantity.dispose();
    notes.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() task) async {
    if (busy || !mounted) return;
    setState(() { busy = true; error = null; success = null; });
    try {
      await task();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _loadCampaigns() async {
    final response = await ref.read(apiServiceProvider).dio.get(root);
    if (!mounted) return;
    campaigns = rows(response.data);
    if (!campaigns.any((c) => c['id'] == campaignId)) {
      campaignId = campaigns.isEmpty ? null : campaigns.first['id'].toString();
    }
    if (campaignId == null) { overview = null; return; }
    await _loadOverview(reset: true);
  }

  Future<void> _loadOverview({bool reset = false}) async {
    final response = await ref.read(apiServiceProvider).dio.get(path);
    if (!mounted) return;
    overview = Map<String, dynamic>.from(response.data as Map);
    if (reset) {
      final start = day(campaign['startDate']);
      final end = day(campaign['endDate']);
      date = today.compareTo(start) < 0 ? start : today.compareTo(end) > 0 ? end : today;
      bookId = books.isEmpty ? null : books.first['id'].toString();
      reportGroup = canReportAll || reportGroups.isEmpty ? null : reportGroups.first['id'].toString();
      report = null;
    }
    _prefill();
  }

  void _prefill() {
    final existing = entries.where((e) => e['bookId'] == bookId && day(e['entryDate']) == date).toList();
    final record = existing.isEmpty ? null : existing.first;
    quantity.text = record?['quantity']?.toString() ?? '';
    notes.text = record?['notes']?.toString() ?? '';
    final existingGroup = record?['groupId']?.toString();
    groupId = record != null ? existingGroup : groups.length == 1 ? groups.first['id'].toString() : null;
    if (!groups.any((g) => g['id'] == groupId)) groupId = null;
  }

  Future<void> _pickDate() async {
    final start = DateTime.parse(day(campaign['startDate']));
    final end = DateTime.parse(day(campaign['endDate']));
    final now = DateTime.parse(today);
    final last = now.isBefore(end) ? now : end;
    if (last.isBefore(start)) return;
    final result = await showDatePicker(context: context, initialDate: DateTime.parse(date), firstDate: start, lastDate: last);
    if (result == null || !mounted) return;
    setState(() { date = fmt(result); _prefill(); });
  }

  Future<void> _save() async {
    final count = int.tryParse(quantity.text.trim());
    if (count == null || count < 0 || count > 100000 || bookId == null) {
      setState(() => error = 'Select a book and enter a whole number from 0 to 100000.');
      return;
    }
    await _run(() async {
      await ref.read(apiServiceProvider).dio.put('$path/entries', data: {
        'bookId': bookId, 'entryDate': date, 'quantity': count,
        'groupId': groupId, 'notes': notes.text.trim(),
      });
      if (!mounted) return;
      await _loadOverview();
      if (mounted) success = 'Daily total saved. Hare Krishna!';
    });
  }

  Future<void> _loadReport() => _run(() async {
    final response = await ref.read(apiServiceProvider).dio.get('$path/report',
      queryParameters: {if (reportGroup != null) 'groupId': reportGroup});
    if (mounted) report = Map<String, dynamic>.from(response.data as Map);
  });

  Widget dropdown(String label, String? selected, List<Map<String, dynamic>> items,
      String Function(Map<String, dynamic>) text, ValueChanged<String?> changed, {String? empty}) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true, value: selected, hint: Text(empty ?? 'Select'),
          items: [
            if (empty != null) DropdownMenuItem<String>(value: '', child: Text(empty)),
            ...items.map((x) => DropdownMenuItem<String>(value: x['id'].toString(),
                child: Text(text(x), overflow: TextOverflow.ellipsis))),
          ],
          onChanged: busy ? null : (v) => changed(v == '' ? null : v),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = overview;
    final canEnter = data != null && campaign['isActive'] == true &&
        today.compareTo(day(campaign['startDate'])) >= 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Book Marathon'), actions: [
        IconButton(onPressed: busy ? null : () => _run(_loadCampaigns), icon: const Icon(Icons.refresh)),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (busy) const LinearProgressIndicator(),
        if (error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        if (success != null) Text(success!, style: const TextStyle(color: Colors.green)),
        if (campaigns.isEmpty && !busy) const Text('No campaigns available. Pull up the refresh button to retry.'),
        if (campaigns.isNotEmpty) dropdown('Campaign', campaignId, campaigns, (c) => c['name'].toString(),
          (v) { if (v != null) _run(() async { campaignId = v; overview = null; report = null; await _loadOverview(reset: true); }); }),
        if (data != null) ...[
          const SizedBox(height: 16),
          Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(campaign['name'].toString(), style: Theme.of(context).textTheme.titleLarge),
            Text('${day(campaign['startDate'])} to ${day(campaign['endDate'])}'),
            const SizedBox(height: 10),
            Text('My total: ${data['totalBooks']} books', style: Theme.of(context).textTheme.headlineSmall),
          ]))),
          if (canEnter && books.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Record distribution', style: Theme.of(context).textTheme.titleLarge),
            const Text('Enter the total copies of this book for this date, not extra copies. Saving again updates the total. Use zero to correct an entry. Dates use UTC.'),
            const SizedBox(height: 12),
            OutlinedButton.icon(onPressed: busy ? null : _pickDate, icon: const Icon(Icons.calendar_today), label: Text(date)),
            const SizedBox(height: 10),
            dropdown('Book', bookId, books, (b) => "${b['title']} · ${b['language']}", (v) => setState(() { bookId = v; _prefill(); })),
            const SizedBox(height: 10),
            dropdown('Group', groupId, groups, (g) => g['name'].toString(), (v) => setState(() => groupId = v), empty: 'No group (individual)'),
            const SizedBox(height: 10),
            TextField(controller: quantity, enabled: !busy, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Daily total copies', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: notes, enabled: !busy, maxLength: 500, maxLines: 2,
                decoration: const InputDecoration(labelText: 'Remarks (optional)', hintText: 'No recipient personal information', border: OutlineInputBorder())),
            FilledButton.icon(onPressed: busy ? null : _save, icon: const Icon(Icons.save), label: const Text('Save daily total')),
          ] else const Padding(padding: EdgeInsets.all(12), child: Text('Distribution entry opens on the campaign start date, once books are available.')),
          const SizedBox(height: 24),
          Text('My history', style: Theme.of(context).textTheme.titleLarge),
          if (!entries.any((e) => (e['quantity'] as num) > 0)) const Text('No books recorded yet.'),
          for (final e in entries.where((e) => (e['quantity'] as num) > 0))
            ListTile(title: Text("${e['book']['title']} · ${e['book']['language']}"),
                subtitle: Text("${day(e['entryDate'])} · ${e['group']?['name'] ?? 'Individual'}"), trailing: Text(e['quantity'].toString())),
          if (canReportAll || reportGroups.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Group report', style: Theme.of(context).textTheme.titleLarge),
            dropdown('Report group', reportGroup, reportGroups, (g) => g['name'].toString(),
                (v) => setState(() { reportGroup = v; report = null; }), empty: canReportAll ? 'All groups' : null),
            FilledButton(onPressed: busy ? null : _loadReport, child: const Text('Load campaign report')),
            if (report != null) ...[
              Text("${report!['totalBooks']} books · ${report!['participants']} participants"),
              for (final e in rows(report!['entries']))
                ListTile(title: Text(e['user']['fullName'].toString()),
                    subtitle: Text("${day(e['entryDate'])} · ${e['book']['title']}"), trailing: Text(e['quantity'].toString())),
            ],
          ],
        ],
      ]),
    );
  }
}
