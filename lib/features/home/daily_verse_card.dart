import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/theme/app_palette.dart';
import '../../core/widgets/devotional_motion.dart';
import '../../data/services/api_service.dart';

/// Only source metadata and Sanskrit come from the backend. The publisher's
/// translation is displayed on the unmodified, official Vedabase page.
class DailyVerse {
  final String day, reference, sanskrit;
  final Uri translationUrl;

  const DailyVerse._({
    required this.day,
    required this.reference,
    required this.sanskrit,
    required this.translationUrl,
  });

  factory DailyVerse.fromJson(Map<String, dynamic> json, String requestedDay) {
    final url = json['translationUrl'];
    final match = url is String
        ? RegExp(r'^https://vedabase\.io/en/library/bg/([1-9][0-9]*)/([1-9][0-9]*)/$').firstMatch(url)
        : null;
    final reference = json['reference'];
    final sanskrit = json['sanskrit'];
    if (json['day'] != requestedDay ||
        json['source'] != 'Vedabase' ||
        match == null ||
        reference != 'Bhagavad-gita ${match.group(1)}.${match.group(2)}' ||
        sanskrit is! String ||
        sanskrit.trim().isEmpty ||
        sanskrit.length > 2000) {
      throw const FormatException('Invalid official verse reference');
    }
    return DailyVerse._(
      day: requestedDay,
      reference: reference as String,
      sanskrit: sanskrit,
      translationUrl: Uri.parse(url as String),
    );
  }

  String get shareText =>
      '$reference\n\n$sanskrit\n\n'
      'Read Srila Prabhupada’s translation and purport on Vedabase:\n'
      '$translationUrl';
}

String dailyVerseLocalDay(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

final dailyVerseProvider = FutureProvider.autoDispose.family<DailyVerse, String>(
  (ref, day) async {
    final response = await ref.read(apiServiceProvider).dio
        .get('/daily-verse', queryParameters: {'day': day})
        .timeout(const Duration(seconds: 12));
    final data = response.data;
    if (data is! Map) throw const FormatException('Invalid verse response');
    return DailyVerse.fromJson(Map<String, dynamic>.from(data), day);
  },
  retry: (_, __) => null, // The card offers an explicit, non-blocking retry.
);

class DailyVerseCard extends ConsumerStatefulWidget {
  const DailyVerseCard({super.key});

  @override
  ConsumerState<DailyVerseCard> createState() => _DailyVerseCardState();
}

class _DailyVerseCardState extends ConsumerState<DailyVerseCard>
    with WidgetsBindingObserver {
  late String day;
  Timer? midnightTimer;

  @override
  void initState() {
    super.initState();
    day = dailyVerseLocalDay(DateTime.now());
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnight();
  }

  void _scheduleMidnight() {
    midnightTimer?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1);
    midnightTimer = Timer(next.difference(now) + const Duration(milliseconds: 100), _refreshDay);
  }

  void _refreshDay() {
    if (!mounted) return;
    final current = dailyVerseLocalDay(DateTime.now());
    if (day != current) setState(() => day = current);
    _scheduleMidnight();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshDay();
      // Pick up same-day backend catalogue corrections on resume.
      ref.invalidate(dailyVerseProvider(day));
    }
  }

  @override
  void dispose() {
    midnightTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(dailyVerseProvider(day));
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.menu_book_rounded, color: context.palette.accentInk),
            const SizedBox(width: 8),
            Expanded(child: Text('Verse of the Day', style: TextStyle(
              fontWeight: FontWeight.w800, fontSize: 18,
              color: context.palette.accentInk,
            ))),
          ]),
          const SizedBox(height: 10),
          result.when(
            // Never show yesterday's data or a local substitute while loading.
            skipLoadingOnRefresh: false,
            skipLoadingOnReload: false,
            loading: () => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const LinearProgressIndicator(),
              const SizedBox(height: 10),
              Text('Loading today’s verse…', style: Theme.of(context).textTheme.bodySmall),
            ]),
            error: (_, __) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Today’s verse is unavailable. Please try again.'),
              TextButton.icon(
                onPressed: () => ref.invalidate(dailyVerseProvider(day)),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
              TextButton(
                onPressed: () => _openExternal(context, Uri.https('vedabase.io', '/en/library/bg/')),
                child: const Text('Open Bhagavad-gita on Vedabase'),
              ),
            ]),
            data: (verse) => DevotionalReveal(
              key: ValueKey(verse.day + verse.reference),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(verse.reference, style: TextStyle(
                  fontWeight: FontWeight.w800, color: context.palette.primary,
                )),
                const SizedBox(height: 10),
                SelectableText(verse.sanskrit, style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w600,
                  color: Color(0xFF1E293B), height: 1.5,
                )),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => VedabaseVerseScreen(verse: verse),
                    )),
                    icon: const Icon(Icons.menu_book_outlined),
                    label: const Text('Read Srila Prabhupada’s translation'),
                  ),
                ),
                Row(children: [
                  Expanded(child: Text('Source: Vedabase · Bhagavad-gita As It Is',
                    style: Theme.of(context).textTheme.bodySmall)),
                  IconButton(
                    tooltip: 'Copy verse and official reference',
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: verse.shareText));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Verse and Vedabase link copied.')),
                        );
                      }
                    },
                    icon: const Icon(Icons.copy_outlined),
                  ),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

Future<void> _openExternal(BuildContext context, Uri uri) async {
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } catch (_) {
    // An unavailable browser must not lead to a substitute translation.
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Unable to open Vedabase. Please try again.')),
    );
  }
}

/// Read the original publisher-authorized page, including its own attribution.
/// No page text is extracted, rewritten, or sent to the Bhakti Steps server.
class VedabaseVerseScreen extends StatefulWidget {
  const VedabaseVerseScreen({super.key, required this.verse});
  final DailyVerse verse;

  @override
  State<VedabaseVerseScreen> createState() => _VedabaseVerseScreenState();
}

class _VedabaseVerseScreenState extends State<VedabaseVerseScreen> {
  late final WebViewController controller;
  int progress = 0;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.disabled)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (request) {
          final uri = Uri.tryParse(request.url);
          final allowed = uri != null && uri.scheme == 'https' &&
              uri.host == 'vedabase.io' && uri.userInfo.isEmpty &&
              (!uri.hasPort || uri.port == 443);
          return allowed ? NavigationDecision.navigate : NavigationDecision.prevent;
        },
        onPageStarted: (_) {
          if (mounted) setState(() { failed = false; progress = 0; });
        },
        onProgress: (value) {
          if (mounted) setState(() => progress = value);
        },
        onPageFinished: (_) {
          if (mounted) setState(() => progress = 100);
        },
        onWebResourceError: (error) {
          if (mounted && error.isForMainFrame == true) {
            setState(() { failed = true; progress = 100; });
          }
        },
      ))
      ..loadRequest(widget.verse.translationUrl);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.verse.reference),
      actions: [
        IconButton(
          tooltip: 'Open original Vedabase page in browser',
          icon: const Icon(Icons.open_in_new),
          onPressed: () => _openExternal(context, widget.verse.translationUrl),
        ),
      ],
    ),
    body: SafeArea(child: Column(children: [
      if (progress < 100 && !failed) LinearProgressIndicator(value: progress / 100),
      if (failed) Expanded(child: Center(child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Unable to load the official Vedabase page.'),
          TextButton.icon(
            onPressed: () {
              setState(() { failed = false; progress = 0; });
              controller.loadRequest(widget.verse.translationUrl);
            },
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
          TextButton(
            onPressed: () => _openExternal(context, widget.verse.translationUrl),
            child: const Text('Open original page in browser'),
          ),
        ]),
      ))) else Expanded(child: WebViewWidget(controller: controller)),
    ])),
  );
}
