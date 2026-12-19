import 'package:flutter/material.dart';
import '../../core/theme/app_palette.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'event_detail_screen.dart';
import 'events_provider.dart';
import '../../core/widgets/devotional_loading_card.dart';
import '../calendar/devotional_calendar_screen.dart';
import '../../data/models/event_model.dart';

class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  static const Color background = Color(0xFFF7F5FC);
  static const Color primary = Color(0xFF433878);
  static const Color primaryDark = Color(0xFF282044);
  static const Color primarySoft = Color(0xFFE7DFF7);
  static const Color textDark = Color(0xFF1E293B);
  static const Color textMuted = Color(0xFF475569);
  static const Color accent = Color(0xFF795022);
  static const Color green = Color(0xFF16A34A);

  @override
  ConsumerState<EventsScreen> createState()=>_EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen>{
  String query='',category='All';
  String view='Upcoming';
  bool get past=>view=='Past';
  @override
  Widget build(BuildContext context) {
    final eventsAsync = ref.watch(eventsProvider);

    return Scaffold(
      backgroundColor: context.palette.background,
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(eventsProvider.future),
        child: eventsAsync.when(
          loading: () => const _LoadingState(),
          error: (error, _) => _ErrorState(error: error.toString(),onRetry:()=>ref.invalidate(eventsProvider)),
          data: (events) {
            final now = DateTime.now();

            final upcomingEvents =
                events
                    .where((event) => event.isActive)
                    .where((event) => past?!event.endsAt.isAfter(now):event.endsAt.isAfter(now))
                    .where((event)=>view!='My Events'||event.rsvpStatus!=null)
                    .where((event) => category=='All'||_category(event)==category)
                    .where((event) => [event.title,event.category,event.description??'',event.locationName??''].join(' ').toLowerCase().contains(query.trim().toLowerCase()))
                    .toList()
                  ..sort((a, b) => past?b.startsAt.compareTo(a.startsAt):a.startsAt.compareTo(b.startsAt));
            final featured=upcomingEvents.where((e)=>e.featured).toList();
            final spotlight=view=='Upcoming'&&query.trim().isEmpty&&category=='All'&&upcomingEvents.isNotEmpty?(featured.isNotEmpty?featured.first:upcomingEvents.first):null;
            final remaining=upcomingEvents.where((e)=>e.id!=spotlight?.id).toList();

            return CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverAppBar(
                  expandedHeight: 116,
                  pinned: true,
                  elevation: 0,
                  backgroundColor: context.palette.primary,
                  foregroundColor: Colors.white,
                  actions:[IconButton(tooltip:'Open devotional calendar',onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const DevotionalCalendarScreen())),icon:const Icon(Icons.calendar_month_outlined))],
                  flexibleSpace: const FlexibleSpaceBar(
                    titlePadding: EdgeInsets.only(left: 20, right: 56, bottom: 16),
                    title: Text(
                      'Devotional Events',
                      maxLines:1,overflow:TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize:18,fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    background: _HeaderBackground(),
                  ),
                ),

                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
                    child: Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                      TextField(onChanged:(v)=>setState(()=>query=v),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Search programmes, venues…')),
                      const SizedBox(height:10),
                      Wrap(spacing:8,children:['Upcoming','My Events','Past'].map((v)=>ChoiceChip(label:Text(v),selected:view==v,onSelected:(_)=>setState(()=>view=v))).toList()),
                      SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:['All','Festivals','Kirtan','Classes','Courses','Seva','Retreats','Other'].map((v)=>Padding(padding:const EdgeInsets.only(right:8),child:ChoiceChip(label:Text(v),selected:category==v,onSelected:(_)=>setState(()=>category=v)))).toList())),
                      const SizedBox(height:12),
                      if(spotlight!=null)...[
                        Text(spotlight.featured?'Featured programme':'Next programme',style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800,color:EventsScreen.textDark)),
                        const SizedBox(height:8),
                        _EventCard(eventId:spotlight.id,title:spotlight.title,category:_beautifyText(spotlight.category),eventMode:_beautifyText(spotlight.eventMode),attendanceMode:_beautifyText(spotlight.attendanceMode),rsvpStatus:spotlight.rsvpStatus,seriesId:spotlight.seriesId,locationName:spotlight.locationName,posterImageUrl:spotlight.posterImageUrl,startsAt:spotlight.startsAt.toLocal(),endsAt:spotlight.endsAt.toLocal()),
                        const SizedBox(height:16),
                      ],
                      Text(view=='My Events'?'My upcoming RSVPs':past?'Past programmes':'Upcoming programmes',style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800,color:EventsScreen.textDark)),
                      Text('${upcomingEvents.length} matching programmes'),
                    ]),
                  ),
                ),

                if (upcomingEvents.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child:Padding(padding:EdgeInsets.all(20),child:Text('No matching programmes. Try a different search or category.'))),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                    sliver: SliverList.separated(
                      itemCount: remaining.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 14),
                      itemBuilder: (context, index) {
                        final event = remaining[index];
                        return _EventCard(
                          compact:true,
                          eventId: event.id,
                          title: event.title,
                          category: _beautifyText(event.category),
                          eventMode: _beautifyText(event.eventMode),
                          attendanceMode: _beautifyText(event.attendanceMode),
                          rsvpStatus:event.rsvpStatus,
                          seriesId:event.seriesId,
                          locationName: event.locationName,
                          posterImageUrl: event.posterImageUrl,
                          startsAt: event.startsAt.toLocal(),
                          endsAt: event.endsAt.toLocal(),
                        );
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  String _category(EventModel e){
    final t=e.title.toLowerCase();
    if(e.category=='festival')return 'Festivals';
    if(e.category=='course')return 'Courses';
    if(e.category=='retreat')return 'Retreats';
    if(e.category=='kirtan'||t.contains('kirtan')||t.contains('kīrtan'))return 'Kirtan';
    if(e.category=='spiritual_class'||e.category=='bhagavatam_class'||e.category=='bhakti_vriksha'||t.contains('class')||t.contains('study'))return 'Classes';
    if(e.category=='seva'||t.contains('seva'))return 'Seva';
    return 'Other';
  }
  static String _beautifyText(String value) {
    return value
        .split('_')
        .map((word) {
          if (word.isEmpty) return word;
          return word[0].toUpperCase() + word.substring(1).toLowerCase();
        })
        .join(' ');
  }
}

class _HeaderBackground extends StatelessWidget {
  const _HeaderBackground();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          decoration:  BoxDecoration(
            gradient: LinearGradient(
              colors: [context.palette.primary, context.palette.primaryDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        Positioned(
          right: -28,
          top: 38,
          child: Icon(
            Icons.auto_awesome_rounded,
            size: 130,
            color: Colors.white.withValues(alpha: 0.13),
          ),
        ),
        Positioned(
          left: 22,
          bottom: 58,
          child: Row(
            children: [
              Icon(
                Icons.temple_hindu_rounded,
                color: Colors.white.withValues(alpha: 0.9),
                size: 28,
              ),
              const SizedBox(width: 10),
              Text(
                'Discover upcoming seva & sanga',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EventCard extends StatelessWidget {
  final String eventId;
  final bool compact;
  final String title;
  final String category;
  final String eventMode;
  final String attendanceMode;
  final String? locationName;
  final String? posterImageUrl;
  final String? rsvpStatus,seriesId;
  final DateTime startsAt;
  final DateTime endsAt;

  const _EventCard({
    required this.eventId,
    this.compact=false,
    required this.title,
    required this.category,
    required this.eventMode,
    required this.attendanceMode,
    required this.locationName,
    required this.posterImageUrl,
    this.rsvpStatus,
    this.seriesId,
    required this.startsAt,
    required this.endsAt,
  });

  @override
  Widget build(BuildContext context) {
    final posterUrl = posterImageUrl?.trim();
    final hasPoster = posterUrl != null && posterUrl.isNotEmpty;

    return Material(
      color: Colors.white,
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18),side:const BorderSide(color:Color(0xFFE5E2DC))),
      clipBehavior:Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => EventDetailScreen(eventId: eventId),
            ),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.045),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!compact&&hasPoster)
                  SizedBox(
                    height: 180,
                    width: double.infinity,
                    child: Image.network(
                      posterUrl,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return Container(
                          color: context.palette.primarySoft,
                          child: const Center(
                            child: CircularProgressIndicator(),
                          ),
                        );
                      },
                      errorBuilder: (_, __, ___) => const _PosterFallback(),
                    ),
                  )
                else if(!compact)
                  const _PosterFallback(),

                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if(compact&&hasPoster) ClipRRect(borderRadius:BorderRadius.circular(12),child:Image.network(posterUrl,width:58,height:76,fit:BoxFit.contain,errorBuilder:(_,__,___)=>_DateBadge(date:startsAt)))
                          else _DateBadge(date: startsAt),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: EventsScreen.textDark,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 9),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _Pill(
                                      label: category,
                                      bg: context.palette.primarySoft,
                                      fg: context.palette.primary,
                                    ),
                                    _Pill(
                                      label: eventMode,
                                      bg: context.palette.secondarySoft,
                                      fg: context.palette.accentInk,
                                    ),
                                    if(seriesId!=null)const _Pill(label:'Recurring',bg:Color(0xFFF3E8FF),fg:Color(0xFF581C87)),
                                    if(rsvpStatus!=null)_Pill(label:rsvpStatus=='going'?'Going':'Interested',bg:const Color(0xFFDCFCE7),fg:const Color(0xFF166534)),
                                    _Pill(
                                      label: attendanceMode,
                                      bg: const Color(0xFFF0FDF4),
                                      fg: EventsScreen.green,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _InfoLine(
                        icon: Icons.schedule_rounded,
                        text:'${DateFormat('EEE, d MMM • h:mm a').format(startsAt)} – ${DateFormat('h:mm a').format(endsAt)}',
                      ),
                      if (locationName != null &&
                          locationName!.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        _InfoLine(
                          icon: Icons.location_on_rounded,
                          text: locationName!,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PosterFallback extends StatelessWidget {
  const _PosterFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 118,
      width: double.infinity,
      decoration:  BoxDecoration(
        gradient: LinearGradient(
          colors: [context.palette.primarySoft, context.palette.secondarySoft],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child:  Center(
        child: Icon(
          Icons.event_available_rounded,
          color: context.palette.primary,
          size: 44,
        ),
      ),
    );
  }
}

class _DateBadge extends StatelessWidget {
  final DateTime date;

  const _DateBadge({required this.date});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 58,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: context.palette.primary,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Text(
            DateFormat('MMM').format(date).toUpperCase(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            DateFormat('dd').format(date),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: EventsScreen.textMuted, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: EventsScreen.textMuted,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    return ListView(padding:const EdgeInsets.fromLTRB(16,24,16,16),children:const [DevotionalLoadingCard(label:'Loading programmes'),SizedBox(height:12),DevotionalLoadingCard(label:'Fetching event details')]);
  }
}

class _ErrorState extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;

  const _ErrorState({required this.error,required this.onRetry});

  String get _friendlyMessage {
    var message = error.trim();

    if (message.startsWith('Exception:')) {
      message = message.replaceFirst('Exception:', '').trim();
    }

    if (message.contains('Session expired') ||
        message.contains('401') ||
        message.contains('login again')) {
      return 'Please login again to view events.';
    }

    if (message.contains('timed out')) {
      return 'Events are taking longer than expected. Please pull down to refresh.';
    }

    if (message.contains('DioException')) {
      return 'Could not load events. Please pull down to refresh.';
    }

    if (message.isEmpty) {
      return 'Could not load events. Please pull down to refresh.';
    }

    return message;
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.cloud_off_outlined,color:EventsScreen.textMuted,size:36),const SizedBox(height:10),Text(_friendlyMessage,textAlign:TextAlign.center,style:const TextStyle(color:EventsScreen.textMuted,height:1.4)),const SizedBox(height:10),OutlinedButton.icon(onPressed:onRetry,icon:const Icon(Icons.refresh),label:const Text('Retry'))]),
        ),
      ),
    );
  }
}
