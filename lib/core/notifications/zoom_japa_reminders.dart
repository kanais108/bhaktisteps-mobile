import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../../data/models/event_model.dart';

bool isZoomJapaTitle(String title) =>
    title.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ') == 'daily zoom japa';

/// Use only the join link supplied by an administrator. Never infer one.
Uri? zoomJapaUri(String? value) {
  final uri = Uri.tryParse(value?.trim() ?? '');
  if (uri == null || uri.scheme != 'https' || uri.userInfo.isNotEmpty || uri.port != 443) return null;
  final host = uri.host.toLowerCase();
  if (!(host == 'zoom.us' || host.endsWith('.zoom.us') ||
      host == 'zoom.com' || host.endsWith('.zoom.com'))) return null;
  if (!RegExp(r'^/(j/[0-9]+|my/[A-Za-z0-9._-]+|wc/join/[0-9]+)/?$').hasMatch(uri.path)) return null;
  return uri;
}

List<EventModel> upcomingZoomJapa(Iterable<EventModel> events, DateTime now) {
  final list = events.where((event) => event.isActive &&
      isZoomJapaTitle(event.title) && zoomJapaUri(event.meetingUrl) != null &&
      event.endsAt.isAfter(now) && event.endsAt.isAfter(event.startsAt)).toList();
  list.sort((a, b) {
    final order = a.startsAt.compareTo(b.startsAt);
    return order == 0 ? a.id.compareTo(b.id) : order;
  });
  return list;
}

const zoomJapaLeadOptions = [5, 10, 15, 30];
const zoomJapaReminderDays = 14;
const zoomJapaReminderBase = 82000;
const zoomJapaReminderLimit = 14;

List<DateTime> zoomJapaReminderTimes(Iterable<EventModel> events,
    {required DateTime now, required int leadMinutes}) {
  if (!zoomJapaLeadOptions.contains(leadMinutes)) throw ArgumentError.value(leadMinutes);
  final end = now.toUtc().add(const Duration(days: zoomJapaReminderDays));
  final times = <DateTime>{};
  for (final event in upcomingZoomJapa(events, now)) {
    final start = event.startsAt.toUtc();
    final at = start.subtract(Duration(minutes: leadMinutes));
    if (start.isBefore(end) && at.isAfter(now)) times.add(at);
  }
  return (times.toList()..sort()).take(zoomJapaReminderLimit).toList();
}

class ZoomJapaReminderState {
  const ZoomJapaReminderState({required this.enabled, required this.lead, required this.pending});
  final bool enabled;
  final int lead, pending;
}

/// Local, opt-in, bounded reminders. Separate ID range from calendar alerts.
/// No meeting URL or private group data is saved in notifications.
class ZoomJapaReminders {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static const _owner = 'zoomJapa.reminder.owner.v1';
  static const _lead = 'zoomJapa.reminder.lead.v1';
  static const _synced = 'zoomJapa.reminder.synced.v1';
  static Future<void> _tail = Future<void>.value();
  static bool get supported => !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
  static bool _ours(int id) => id >= zoomJapaReminderBase && id < zoomJapaReminderBase + zoomJapaReminderLimit;

  static Future<T> _serial<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  static Future<void> _init() async {
    if (!supported) throw UnsupportedError('Mobile notifications only');
    tzdata.initializeTimeZones();
    await _plugin.initialize(settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(requestAlertPermission: false,
        requestBadgePermission: false, requestSoundPermission: false),
    ));
  }
  static Future<bool> _permission() async {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: false, sound: true) ?? false;
    }
    return await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission() ?? false;
  }
  static bool _signedIn(SharedPreferences prefs, String userId) =>
      prefs.getString('user_id') == userId && (prefs.getString('auth_token')?.isNotEmpty ?? false);

  static int _readLead(SharedPreferences prefs) {
    final value = prefs.get(_lead);
    return value is int && zoomJapaLeadOptions.contains(value) ? value : 10;
  }

  static Future<void> _clear() async {
    for (final request in await _plugin.pendingNotificationRequests()) {
      if (_ours(request.id)) await _plugin.cancel(id: request.id);
    }
  }

  static Future<ZoomJapaReminderState> state(String userId) => _serial(() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getString(_owner) == userId && _signedIn(prefs, userId);
    if (!supported) return const ZoomJapaReminderState(enabled: false, lead: 10, pending: 0);
    await _init();
    final requests = await _plugin.pendingNotificationRequests();
    return ZoomJapaReminderState(enabled: enabled, lead: enabled ? _readLead(prefs) : 10,
      pending: enabled ? requests.where((r) => _ours(r.id)).length : 0);
  });

  /// Reconcile when Home is revisited/foregrounded, at most every 30 minutes.
  static Future<int?> renewalLead(String userId) async {
    if (!supported) return null;
    final prefs = await SharedPreferences.getInstance();
    if (!_signedIn(prefs, userId) || prefs.getString(_owner) != userId) return null;
    final last = prefs.getInt(_synced);
    final elapsed = DateTime.now().millisecondsSinceEpoch - (last ?? 0);
    if (last != null && elapsed >= 0 && elapsed < 1800000) return null;
    return _readLead(prefs);
  }

  /// The caller must obtain a fresh, server-authorized event list first.
  static Future<int> schedule(String userId, List<EventModel> events,
      {required int leadMinutes, required bool askPermission}) => _serial(() async {
    final prefs = await SharedPreferences.getInstance();
    if (!_signedIn(prefs, userId)) throw StateError('Sign in again to manage reminders.');
    if (!askPermission) {
      if (prefs.getString(_owner) != userId) return 0;
      // A manual preference change may have occurred during the network refresh.
      leadMinutes = _readLead(prefs);
    }
    final times = zoomJapaReminderTimes(events, now: DateTime.now(), leadMinutes: leadMinutes);
    await _init();
    if (askPermission && !await _permission()) {
      throw StateError('Notifications are disabled. Enable them in phone settings.');
    }
    if (!_signedIn(prefs, userId)) throw StateError('Account changed. Try again.');
    final existing = await _plugin.pendingNotificationRequests();
    final other = existing.where((r) => !_ours(r.id)).length;
    final available = defaultTargetPlatform == TargetPlatform.iOS
        ? (60 - other).clamp(0, zoomJapaReminderLimit).toInt() : zoomJapaReminderLimit;
    // Save ownership before scheduling, so partial failures can also be cleared.
    if (!await prefs.setString(_owner, userId) || !await prefs.setInt(_lead, leadMinutes)) {
      throw StateError('Unable to save reminder preference.');
    }
    await prefs.remove(_synced);
    await _clear();
    var count = 0;
    for (final at in times.take(available)) {
      if (!_signedIn(prefs, userId)) {
        await _clear();
        throw StateError('Account changed. Reminders cleared.');
      }
      if (!at.isAfter(DateTime.now())) continue;
      await _plugin.zonedSchedule(
        id: zoomJapaReminderBase + count,
        title: 'Daily Zoom Japa',
        body: 'Chant together. Open Bhakti Steps to view your next session.',
        scheduledDate: tz.TZDateTime.from(at, tz.getLocation('UTC')),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails('zoom_japa_reminders', 'Daily Zoom Japa',
            channelDescription: 'Optional daily chanting reminders',
            importance: Importance.high, priority: Priority.high),
          iOS: DarwinNotificationDetails(),
        ), androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
      count++;
    }
    await prefs.setInt(_synced, DateTime.now().millisecondsSinceEpoch);
    return count;
  });

  static Future<void> disable(String userId) => _serial(() async {
    final prefs = await SharedPreferences.getInstance();
    if (!_signedIn(prefs, userId)) throw StateError('Sign in again.');
    if (prefs.getString(_owner) != userId) return;
    await _init();
    await _clear();
    await prefs.remove(_owner);
    await prefs.remove(_lead);
    await prefs.remove(_synced);
  });

  /// Best-effort cleanup on logout/account changes. Keep ownership marker
  /// on failure for a later retry; notification errors must not prevent login.
  static Future<void> clearForDifferentUser(String? userId) => _serial(() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final owner = prefs.getString(_owner);
      if (owner == null || owner == userId) return;
      if (supported) {
        await _init();
        await _clear();
      }
      await prefs.remove(_owner);
      await prefs.remove(_lead);
      await prefs.remove(_synced);
    } catch (_) {}
  });
}
