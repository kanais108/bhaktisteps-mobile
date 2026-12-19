import 'package:flutter/material.dart';
import '../../core/theme/app_palette.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'events_provider.dart';
import 'event_actions.dart';

class EventDetailScreen extends ConsumerWidget {
  final String eventId;

  const EventDetailScreen({super.key, required this.eventId});

  static const Color background = Color(0xFFF7F5FC);
  static const Color primary = Color(0xFF433878);
  static const Color textDark = Color(0xFF1E293B);
  static const Color textMuted = Color(0xFF475569);
  static const Color accent = Color(0xFF795022);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventsAsync = ref.watch(eventsProvider);

    return Scaffold(
      backgroundColor: context.palette.background,
      body: eventsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _ErrorState(error: error.toString()),
        data: (events) {
          final matches = events.where((e) => e.id == eventId).toList();

          if (matches.isEmpty) {
            return const _NotFoundState();
          }

          final event = matches.first;
          final start = event.startsAt.toLocal();
          final end = event.endsAt.toLocal();

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight:
                    event.posterImageUrl != null &&
                        event.posterImageUrl!.trim().isNotEmpty
                    ? 280
                    : 150,
                pinned: true,
                backgroundColor: context.palette.primary,
                foregroundColor: Colors.white,
                flexibleSpace: FlexibleSpaceBar(
                  titlePadding: const EdgeInsets.only(
                    left: 56,
                    right: 16,
                    bottom: 14,
                  ),
                  title: Text(
                    event.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  background:
                      event.posterImageUrl != null &&
                          event.posterImageUrl!.trim().isNotEmpty
                      ? GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => _FullScreenPoster(
                                  imageUrl: event.posterImageUrl!,
                                ),
                              ),
                            );
                          },
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Hero(
                                tag: event.posterImageUrl!,
                                child: Image.network(
                                  event.posterImageUrl!,
                                  fit: BoxFit.contain,
                                  errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.image_not_supported_outlined,color:Colors.white,size:48)),
                                ),
                              ),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.12),
                                      Colors.black.withValues(alpha: 0.65),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : Container(
                          decoration:  BoxDecoration(
                            gradient: LinearGradient(
                              colors: [context.palette.primary, context.palette.primaryDark],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.event_available_rounded,
                              color: Colors.white,
                              size: 72,
                            ),
                          ),
                        ),
                ),
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              event.title,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                color: textDark,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _Pill(
                                  label: _beautify(event.category),
                                  bg: context.palette.primarySoft,
                                  fg: context.palette.primary,
                                ),
                                _Pill(
                                  label: _beautify(event.eventMode),
                                  bg: context.palette.secondarySoft,
                                  fg: context.palette.accentInk,
                                ),
                                _Pill(
                                  label: _beautify(event.attendanceMode),
                                  bg: const Color(0xFFF0FDF4),
                                  fg: const Color(0xFF16A34A),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      _Card(
                        child: Column(
                          children: [
                            _InfoRow(
                              icon: Icons.calendar_today_rounded,
                              title: 'Date',
                              value: DateFormat(
                                'EEEE, dd MMM yyyy',
                              ).format(start),
                            ),
                            const Divider(height: 24),
                            _InfoRow(
                              icon: Icons.schedule_rounded,
                              title: 'Time (device time zone)',
                              value:
                                  '${DateFormat('hh:mm a').format(start)} - ${DateFormat('hh:mm a').format(end)}',
                            ),
                            if (event.locationName != null &&
                                event.locationName!.trim().isNotEmpty) ...[
                              const Divider(height: 24),
                              _InfoRow(
                                icon: Icons.location_on_rounded,
                                title: 'Location',
                                value: event.locationName!,
                              ),
                            ],
                          ],
                        ),
                      ),

                      if (event.description != null &&
                          event.description!.trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        _Card(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'About this event',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  color: textDark,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                event.description!,
                                style: const TextStyle(
                                  fontSize: 14,
                                  height: 1.55,
                                  color: textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height:14),
                      EventActions(event:event),
                      const SizedBox(height: 22),

                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton.icon(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.arrow_back_rounded),
                          label: const Text('Back to Events'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: context.palette.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static String _beautify(String value) {
    return value
        .split('_')
        .map((word) {
          if (word.isEmpty) return word;
          return word[0].toUpperCase() + word.substring(1).toLowerCase();
        })
        .join(' ');
  }
}

class _Card extends StatelessWidget {
  final Widget child;

  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.045),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final primary = context.palette.primary;
    const textDark = Color(0xFF1E293B);
    const textMuted = Color(0xFF475569);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: context.palette.primarySoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: primary, size: 21),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  color: textDark,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;

  const _Pill({required this.label, required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _NotFoundState extends StatelessWidget {
  const _NotFoundState();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(title: const Text('Event Details')),
      body: const Center(
        child: Text(
          'Event not found',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String error;

  const _ErrorState({required this.error});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(title: const Text('Event Details')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Could not load event.\n$error',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

class _FullScreenPoster extends StatelessWidget {
  final String imageUrl;

  const _FullScreenPoster({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        child: Hero(
          tag: imageUrl,
          child: InteractiveViewer(
            minScale: 0.5,
            maxScale: 4,
            child: Image.network(
              imageUrl,
              fit: BoxFit.contain,
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                );
              },
              errorBuilder: (context, error, stackTrace) {
                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.broken_image,
                      color: Colors.white,
                      size: 60,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Image failed to load',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
