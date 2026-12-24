import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/devotional_motion.dart';
import '../../core/notifications/zoom_japa_reminders.dart';
import '../../data/models/event_model.dart';
import '../users/user_session_provider.dart';
import 'events_provider.dart';

String _time(EventModel event) {
  final start = event.startsAt.toLocal(), end = event.endsAt.toLocal();
  final format = start.day == end.day && start.month == end.month && start.year == end.year ? 'h:mm a' : 'd MMM, h:mm a';
  return '${DateFormat('EEE, d MMM • h:mm a').format(start)} – ${DateFormat(format).format(end)} (${start.timeZoneName})';
}
void _message(BuildContext context, String text) {
  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

/// Re-fetch authorization and the link on each join; never open stale links.
Future<void> _join(BuildContext context, WidgetRef ref, EventModel event) async {
  final userId = ref.read(selectedUserProvider)?.id;
  if (userId == null) return;
  try {
    final events = await ref.refresh(eventsProvider.future);
    if (!context.mounted || ref.read(selectedUserProvider)?.id != userId) return;
    final matches = upcomingZoomJapa(events, DateTime.now()).where((e) => e.id == event.id);
    final uri = matches.isEmpty ? null : zoomJapaUri(matches.first.meetingUrl);
    if (uri == null) {
      _message(context, 'This session is no longer available. Check the updated schedule.');
      return;
    }
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      _message(context, 'Could not open Zoom. Check that Zoom or a browser is available.');
    }
  } catch (_) {
    _message(context, 'Could not verify the meeting link. Refresh and try again.');
  }
}

class ZoomJapaHomeCard extends ConsumerStatefulWidget {
  const ZoomJapaHomeCard({super.key});
  @override ConsumerState<ZoomJapaHomeCard> createState() => _ZoomJapaHomeCardState();
}
class _ZoomJapaHomeCardState extends ConsumerState<ZoomJapaHomeCard> with WidgetsBindingObserver {
  bool _renewing = false, _joining = false;
  @override void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _renew(); });
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _renew();
  }
  @override void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  Future<void> _renew() async {
    if (!mounted || _renewing) return;
    final user = ref.read(selectedUserProvider);
    if (user == null) return;
    _renewing = true;
    try {
      final lead = await ZoomJapaReminders.renewalLead(user.id);
      if (lead == null || !mounted || ref.read(selectedUserProvider)?.id != user.id) return;
      final events = await ref.refresh(eventsProvider.future);
      if (!mounted || ref.read(selectedUserProvider)?.id != user.id) return;
      await ZoomJapaReminders.schedule(user.id, events, leadMinutes: lead, askPermission: false);
    } catch (_) {
      // Preserve previous schedule if refreshing the event feed fails.
    } finally { _renewing = false; }
  }
  void _settings() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ZoomJapaScreen()));
  @override Widget build(BuildContext context) {
    final events = ref.watch(eventsProvider).asData?.value;
    final sessions = upcomingZoomJapa(events ?? [], DateTime.now());
    if (sessions.isEmpty) return const SizedBox.shrink();
    final event = sessions.first, palette = context.palette;
    final started = !event.startsAt.isAfter(DateTime.now());
    return Padding(padding: const EdgeInsets.only(bottom: 14), child: DevotionalReveal(child: Card(
      margin: EdgeInsets.zero, color: palette.primary,
      child: Padding(padding: const EdgeInsets.all(16), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.videocam_outlined, color: Colors.white, size: 27)),
            const SizedBox(width: 12),
            const Expanded(child: Text('Daily Zoom Japa', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800))),
            IconButton(tooltip: 'Zoom Japa reminders', color: Colors.white, onPressed: _settings,
              icon: const Icon(Icons.notifications_outlined)),
          ]),
          const SizedBox(height: 8),
          Text(started ? 'Scheduled session now' : 'Next scheduled session', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(_time(event), style: const TextStyle(color: Colors.white, fontSize: 13)),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: palette.primary),
            onPressed: _joining ? null : () async {
              setState(() => _joining = true);
              try { await _join(context, ref, event); }
              finally { if (mounted) setState(() => _joining = false); }
            }, icon: const Icon(Icons.video_call_outlined), label: Text(_joining ? 'Checking meeting…' : 'Join Zoom'),
          )),
          Align(alignment: Alignment.centerRight, child: TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.white), onPressed: _settings,
            child: const Text('Schedule & reminders'))),
        ],
      )),
    )));
  }
}

class ZoomJapaScreen extends ConsumerStatefulWidget {
  const ZoomJapaScreen({super.key});
  @override ConsumerState<ZoomJapaScreen> createState() => _ZoomJapaScreenState();
}
class _ZoomJapaScreenState extends ConsumerState<ZoomJapaScreen> {
  bool _busy = false, _readFailed = false;
  ZoomJapaReminderState? _state;
  int _lead = 10;
  String? _status;
  @override void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.invalidate(eventsProvider);
        _read();
      }
    });
  }
  Future<void> _read() async {
    final id = ref.read(selectedUserProvider)?.id;
    if (id == null) return;
    try {
      final result = await ZoomJapaReminders.state(id);
      if (!mounted || ref.read(selectedUserProvider)?.id != id) return;
      setState(() { _state = result; _lead = result.lead; _readFailed = false; });
    } catch (_) { if (mounted) setState(() => _readFailed = true); }
  }
  Future<void> _apply({bool disable = false}) async {
    final id = ref.read(selectedUserProvider)?.id;
    if (id == null || _busy) return;
    setState(() { _busy = true; _status = null; });
    try {
      if (disable) {
        await ZoomJapaReminders.disable(id);
        if (mounted) setState(() => _status = 'Zoom Japa reminders cleared.');
      } else {
        final events = await ref.refresh(eventsProvider.future);
        if (!mounted || ref.read(selectedUserProvider)?.id != id) return;
        final count = await ZoomJapaReminders.schedule(id, events, leadMinutes: _lead, askPermission: true);
        if (mounted) setState(() => _status = '$count reminders scheduled for available sessions in the next 14 days.');
      }
    } catch (e) {
      if (mounted) setState(() => _status = e is StateError ? e.message.toString()
          : 'Unable to update reminders. Check permissions and connection, then retry.');
    } finally {
      if (mounted) { await _read(); if (mounted) setState(() => _busy = false); }
    }
  }
  @override Widget build(BuildContext context) {
    final user = ref.watch(selectedUserProvider), events = ref.watch(eventsProvider);
    final sessions = upcomingZoomJapa(events.asData?.value ?? [], DateTime.now());
    return Scaffold(appBar: AppBar(title: const Text('Daily Zoom Japa'), actions: [
      IconButton(tooltip: 'Refresh schedule', onPressed: _busy ? null : () => ref.invalidate(eventsProvider), icon: const Icon(Icons.refresh))
    ]), body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
      Text('Chant together', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      const Text('Join your congregation’s scheduled online chanting sessions. Times shown in your device time zone.'),
      const SizedBox(height: 16),
      if (events.isLoading) const LinearProgressIndicator()
      else if (events.hasError) OutlinedButton.icon(onPressed: () => ref.invalidate(eventsProvider),
        icon: const Icon(Icons.refresh), label: const Text('Unable to load schedule — retry'))
      else if (sessions.isEmpty) const Card(child: ListTile(title: Text('No upcoming Zoom Japa sessions'),
        subtitle: Text('Your administrator can add scheduled sessions with a Zoom join link.')))
      else ...sessions.take(14).map((event) => Padding(padding: const EdgeInsets.only(bottom: 8),
        child: Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_time(event), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            FilledButton.icon(onPressed: _busy || user == null ? null : () async {
              setState(() => _busy = true);
              try { await _join(context, ref, event); }
              finally { if (mounted) setState(() => _busy = false); }
            }, icon: const Icon(Icons.videocam_outlined), label: const Text('Join Zoom')),
          ],
        ))),
      )),
      const SizedBox(height: 16),
      Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(Icons.notifications_active_outlined, color: context.palette.primary),
            const SizedBox(width: 10), const Expanded(child: Text('Japa reminders', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)))]),
          const SizedBox(height: 8),
          if (!ZoomJapaReminders.supported) const Text('Reminders are available on Android and iPhone.')
          else ...[
            if (_state != null) Text(_state!.enabled ? '${_state!.pending} pending reminders on this device' : 'Reminders are off')
            else if (_readFailed) const Text('Could not read pending reminders. Try again.')
            else const Text('Checking reminder settings…'),
            const SizedBox(height: 10),
            const Text('Notify me before each session'),
            Wrap(spacing: 8, children: [
              for (final minutes in zoomJapaLeadOptions)
                ChoiceChip(label: Text('$minutes min'), selected: _lead == minutes,
                  onSelected: _busy ? null : (_) => setState(() => _lead = minutes)),
            ]),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _busy || user == null || events.asData == null || (sessions.isEmpty && _state?.enabled != true)
                ? null : () => _apply(),
              icon: const Icon(Icons.notifications_outlined),
              label: Text(_state?.enabled == true ? 'Refresh reminders' : 'Enable reminders')),
            if (_state?.enabled == true || _readFailed)
              TextButton(onPressed: _busy || user == null ? null : () => _apply(disable: true), child: const Text('Turn off reminders')),
            if (_busy) const LinearProgressIndicator(),
            if (_status != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_status!)),
            const SizedBox(height: 8),
            const Text('Reminders are optional. Up to 14 future sessions are scheduled; revisiting Home refreshes them when connected. If the timetable changes, reopen the app and refresh reminders. The phone may deliver alerts late. Links are never included in notifications.'),
          ],
        ],
      ))),
    ])));
  }
}
