import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/theme/app_palette.dart';
import '../../core/widgets/devotional_motion.dart';
import '../../data/services/api_service.dart';

/// The backend supplies a verified canonical reference, never scripture text.
/// Both the original verse and translation are read on Vedabase.
class DailyVerse {
  final String day, scripture, reference;
  final Uri translationUrl;

  const DailyVerse._({
    required this.day,
    required this.scripture,
    required this.reference,
    required this.translationUrl,
  });

  factory DailyVerse.fromJson(Map<String, dynamic> json, String requestedDay) {
    final url = json['translationUrl'];
    final match = url is String
        ? RegExp(r'^https://vedabase\.io/en/library/(bg|sb|cc|iso|noi)/([^?#]+)/$').firstMatch(url)
        : null;
    final reference = match == null
        ? null
        : _referenceFor(match.group(1)!, match.group(2)!.split('/'));
    if (json['day'] != requestedDay ||
        json['source'] != 'Vedabase' ||
        json['translationAuthor'] != 'Srila Prabhupada' ||
        match == null ||
        reference == null ||
        json['scripture'] != match.group(1) ||
        json['reference'] != reference) {
      throw const FormatException('Invalid Prabhupada Vedabase verse reference');
    }
    return DailyVerse._(
      day: requestedDay,
      scripture: match.group(1)!,
      reference: reference,
      translationUrl: Uri.parse(url as String),
    );
  }

  /// Validate the canonical URL and its label; the backend owns each book's
  /// verified chapter/verse catalogue and combined-page ranges.
  static String? _referenceFor(String scripture, List<String> parts) {
    int? number(String part) => RegExp(r'^[1-9][0-9]{0,3}$').hasMatch(part)
        ? int.tryParse(part) : null;
    bool numberedVerse(String part, {int max = 9999}) {
      final bounds = part.split('-');
      if (bounds.length > 2) return false;
      final start = number(bounds.first), end = number(bounds.last);
      return start != null && end != null && end <= max &&
          (bounds.length == 1 || start < end);
    }

    switch (scripture) {
      case 'bg':
        if (parts.length != 2 || (number(parts[0]) ?? 99) > 18 ||
            !numberedVerse(parts[1])) return null;
        return 'Bhagavad-gita ${parts.join('.')}';
      case 'sb':
        if (parts.length != 3) return null;
        final canto = number(parts[0]), chapter = number(parts[1]);
        if (canto == null || chapter == null) return null;
        const chapterCounts = [19, 10, 33, 31, 26, 19, 15, 24, 24, 13];
        if (canto > chapterCounts.length || chapter > chapterCounts[canto - 1]) return null;
        if (canto == 4 && chapter == 29) {
          const supplementary = {
            '1a-2a': 'Texts 29.1a-2a',
            '1b': 'Text 29.1b',
            '2b': 'Text 29.2b',
          };
          if (supplementary.containsKey(parts[2])) {
            return 'Srimad-Bhagavatam 4.29.${supplementary[parts[2]]}';
          }
        }
        if (!numberedVerse(parts[2], max: canto == 10 && chapter == 13 ? 64 : 9999)) return null;
        return 'Srimad-Bhagavatam ${parts.join('.')}';
      case 'cc':
        if (parts.length != 3) return null;
        const chapterCounts = {'adi': 17, 'madhya': 25, 'antya': 20};
        final lila = parts[0], chapter = number(parts[1]);
        if (chapter == null || !chapterCounts.containsKey(lila) ||
            chapter > chapterCounts[lila]! || !numberedVerse(parts[2])) return null;
        return 'Caitanya-caritamrta ${lila[0].toUpperCase()}${lila.substring(1)} ${parts[1]}.${parts[2]}';
      case 'iso':
        if (parts.length != 1) return null;
        if (parts[0] == 'invocation') return 'Sri Isopanisad Invocation';
        if ((number(parts[0]) ?? 99) > 18) return null;
        return 'Sri Isopanisad Mantra ${parts[0]}';
      case 'noi':
        if (parts.length != 1 || (number(parts[0]) ?? 99) > 11) return null;
        return 'Nectar of Instruction Text ${parts[0]}';
      default:
        return null;
    }
  }

  String get shareText =>
      '$reference\n\n'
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
                onPressed: () => _openExternal(context, Uri.https('vedabase.io', '/en/library/')),
                child: const Text('Open Vedabase library'),
              ),
            ]),
            data: (verse) => DevotionalReveal(
              key: ValueKey(verse.day + verse.reference),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(verse.reference, style: TextStyle(
                  fontWeight: FontWeight.w800, color: context.palette.primary,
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
                  Expanded(child: Text('Source: Vedabase · Srila Prabhupada',
                    style: Theme.of(context).textTheme.bodySmall)),
                  IconButton(
                    tooltip: 'Copy official verse reference',
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: verse.shareText));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Verse reference and Vedabase link copied.')),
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
          final selectedPage = !request.isMainFrame ||
              request.url.split('#').first == widget.verse.translationUrl.toString();
          return allowed && selectedPage
              ? NavigationDecision.navigate : NavigationDecision.prevent;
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
