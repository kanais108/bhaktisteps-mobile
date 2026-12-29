import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/devotional_motion.dart';
import '../../core/widgets/devotional_loading_card.dart';
import '../users/user_session_provider.dart';
import '../members/member_sadhana_screen.dart';
import '../members/member_sadhana_detail_screen.dart';
import '../attendance/attendance_screen.dart';
import 'leadership_models.dart';
import 'leadership_provider.dart';
import 'leadership_trend.dart';
import 'leadership_operations.dart';
import 'workspace.dart';

class LeadershipHomeLink extends ConsumerWidget {
  const LeadershipHomeLink({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(selectedUserProvider);
    if (user == null || !user.isLeader) return const SizedBox.shrink();
    return Padding(padding: const EdgeInsets.only(top: 12), child: DevotionalReveal(
      child: Card(margin: EdgeInsets.zero, color: context.palette.primarySoft,
        child: ListTile(
          leading: Icon(Icons.groups_outlined, color: context.palette.primary, size: 32),
          title: const Text('Leadership Centre', style: TextStyle(fontWeight: FontWeight.w800)),
          subtitle: const Text('Care for your members · insights & reports'),
          trailing: Icon(Icons.chevron_right_rounded, color: context.palette.primary),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => const LeadershipScreen(),
          )),
        ),
      ),
    ));
  }
}

class LeadershipScreen extends ConsumerStatefulWidget {
  const LeadershipScreen({super.key});
  @override
  ConsumerState<LeadershipScreen> createState() => _LeadershipScreenState();
}

class _LeadershipScreenState extends ConsumerState<LeadershipScreen> {
  int days = 7;
  bool showMembers = false;
  String query = '';
  String filter = 'All';
  late final String? ownerId;

  @override
  void initState() {
    super.initState();
    ownerId = ref.read(selectedUserProvider)?.id;
  }

  @override
  Widget build(BuildContext context) {
    final actor = ref.watch(selectedUserProvider);
    if (actor == null || !actor.isLeader || actor.id != ownerId) {
      return Scaffold(appBar: AppBar(title: const Text('Leadership Centre')),
        body: const Center(child: Padding(padding: EdgeInsets.all(24),
          child: Text('Leadership access required. Sign in with your authorised account.'))));
    }
    final request = (actorId: actor.id, day: leadershipDay(DateTime.now()), days: days);
    final provider = leadershipOverviewProvider(request);
    final result = ref.watch(provider);
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(title: const Text('Leadership Centre'), actions: [
        IconButton(tooltip: 'Refresh leadership overview', onPressed: () => ref.invalidate(provider),
          icon: const Icon(Icons.refresh_rounded)),
      ]),
      body: SafeArea(top: false, child: RefreshIndicator(
        onRefresh: () async { try { await ref.refresh(provider.future); } catch (_) {} },
        child: ListView(physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            Text('Care · Guide · Serve', style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: context.palette.primary, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(actor.role == 'SUPER_ADMIN' || actor.role == 'CIRCLE_LEADER'
                ? 'Active devotees within your existing organisation-wide read access.'
                : 'Active devotees in your authorised member-report scope.'),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 4, children: [
              ChoiceChip(label: const Text('Last 7 days'), selected: days == 7,
                onSelected: (_) => setState(() => days = 7)),
              ChoiceChip(label: const Text('Last 30 days'), selected: days == 30,
                onSelected: (_) => setState(() => days = 30)),
            ]),
            Wrap(spacing: 8, runSpacing: 4, children: [
              ChoiceChip(label: const Text('Overview'), selected: !showMembers,
                onSelected: (_) => setState(() => showMembers = false)),
              ChoiceChip(label: const Text('My Members'), selected: showMembers,
                onSelected: (_) => setState(() => showMembers = true)),
            ]),
            const SizedBox(height: 12),
            result.when(
              skipLoadingOnRefresh: false, skipLoadingOnReload: false,
              loading: () => const DevotionalLoadingCard(label: 'Loading authorised member overview'),
              error: (_, __) => Card(child: Padding(padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Unable to load leadership insights. Check your access or connection.'),
                  TextButton.icon(onPressed: () => ref.invalidate(provider),
                    icon: const Icon(Icons.refresh), label: const Text('Retry')),
                ]),
              )),
              data: (data) => DevotionalReveal(key: ValueKey('${data.toDay}-${data.days}'),
                child: showMembers ? _MembersPanel(data: data, query: query, filter: filter,
                  onQuery: (value) => setState(() => query = value),
                  onFilter: (value) => setState(() => filter = value),
                  onMember: (member) => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => MemberSadhanaDetailScreen(member: member.user),
                  ))) : LeadershipOverviewPanel(data: data,
                    onMembers: () => setState(() => showMembers = true)),
              ),
            ),
            const SizedBox(height: 20),
            Text('Leadership tools', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            const WorkspaceLinks(),
            const LeadershipCareLink(),
            const LeadershipOperationLink(operation: LeadershipOperation.announcements, subtitle: 'Send updates to selected members'),
            const LeadershipOperationLink(operation: LeadershipOperation.zoom, subtitle: 'Review and import signed Japa reports'),
            const LeadershipOperationLink(operation: LeadershipOperation.reports, subtitle: 'Consolidated weekly and monthly Excel'),

            Card(child: ListTile(
              leading: Icon(Icons.description_outlined, color: context.palette.primary),
              title: const Text('Sadhana reports'),
              subtitle: const Text('Existing member Excel and email reports'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MemberSadhanaScreen())),
            )),
            Card(child: ListTile(
              leading: Icon(Icons.fact_check_outlined, color: context.palette.primary),
              title: const Text('Attendance'),
              subtitle: const Text('Existing programme attendance tools'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AttendanceScreen())),
            )),
          ],
        ),
      )),
    );
  }
}

class LeadershipOverviewPanel extends StatelessWidget {
  const LeadershipOverviewPanel({super.key, required this.data, required this.onMembers});
  final LeadershipOverview data;
  final VoidCallback onMembers;
  @override
  Widget build(BuildContext context) {
    final count = data.members.length;
    final maxEntries = count * data.days;
    final totals = data.totals;
    final rate = maxEntries == 0 ? null : totals.submitted / maxEntries;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(
        color: context.palette.primary, borderRadius: BorderRadius.circular(22)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Active devotees', style: TextStyle(color: Colors.white70)),
          Text('$count', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: Colors.white)),
          const SizedBox(height: 10),
          Text('${data.submittedToday} / $count submitted today', style: const TextStyle(
            fontWeight: FontWeight.w700, color: Colors.white)),
          if (count > 0) ...[
            const SizedBox(height: 10),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: (data.submittedToday / count).clamp(0.0, 1.0).toDouble()),
              duration: devotionalMotionDuration(context, milliseconds: 350),
              builder: (_, value, __) => LinearProgressIndicator(value: value,
                color: Colors.white, backgroundColor: Colors.white24, minHeight: 6),
            ),
          ],
          const SizedBox(height: 8),
          TextButton(onPressed: onMembers, style: TextButton.styleFrom(foregroundColor: Colors.white),
            child: const Text('View my members')),
        ]),
      ),
      const SizedBox(height: 12),
      if (count == 0) const Card(child: Padding(padding: EdgeInsets.all(16),
        child: Text('No active devotees in your authorised scope.'))),
      Text('${DateFormat('d MMM').format(DateTime.parse(data.fromDay))} – ${DateFormat('d MMM yyyy').format(DateTime.parse(data.toDay))}',
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      _MetricGrid(items: [
        ('Submitted records', '${totals.submitted} / $maxEntries', Icons.check_circle_outline),
        ('Avg rounds / recorded entry', totals.averageRounds?.toStringAsFixed(1) ?? '—', Icons.self_improvement_rounded),
        ('Combined reading', '${totals.readingMinutes} min', Icons.menu_book_outlined),
        ('Recorded hearing', totals.hearingMinutes == null ? '—' : '${totals.hearingMinutes} min', Icons.headphones_rounded),
      ]),
      const SizedBox(height: 8),
      Text(rate == null ? 'No eligible members.' : '${(rate * 100).toStringAsFixed(0)}% submission coverage (current members × selected days).',
        style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: 14),
      LeadershipTrend(points: data.timeline),
      const SizedBox(height: 8),
      Text('These are records for care and encouragement, not rankings or measures of devotion. A missing submission does not mean missed practice.',
        style: Theme.of(context).textTheme.bodySmall),
    ]);
  }
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.items});
  final List<(String, String, IconData)> items;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final columns = constraints.maxWidth >= 300 && MediaQuery.textScalerOf(context).scale(14) <= 20 ? 2 : 1;
    final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
    return Wrap(spacing: 10, runSpacing: 10, children: [
      for (final item in items) SizedBox(width: width, child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(color: context.palette.primarySoft,
          borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(item.$3, color: context.palette.primary),
          const SizedBox(height: 6),
          Text(item.$2, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800,
            color: context.palette.primary)),
          const SizedBox(height: 4),
          Text(item.$1, style: Theme.of(context).textTheme.bodySmall),
        ]),
      )),
    ]);
  });
}

class _MembersPanel extends ConsumerStatefulWidget {
  const _MembersPanel({required this.data, required this.query, required this.filter,
    required this.onQuery, required this.onFilter, required this.onMember});
  final LeadershipOverview data;
  final String query, filter;
  final ValueChanged<String> onQuery, onFilter;
  final ValueChanged<LeadershipMember> onMember;
  @override ConsumerState<_MembersPanel> createState()=>_MembersPanelState();
}
class _MembersPanelState extends ConsumerState<_MembersPanel>{
  String? group;
  @override
  Widget build(BuildContext context) {
    final actor=ref.watch(selectedUserProvider);
    final canFilter=actor!=null&&canFilterGroups(actor.role);
    final directory=canFilter?ref.watch(workspaceProvider((actorId:actor.id,resource:'directory'))):null;
    final loaded=directory?.asData?.value;
    final groups=loaded==null?<Map<String,dynamic>>[]:directoryGroups(loaded);
    final scoped=loaded==null?<String>{}:directoryMembers(loaded).where((row)=>inWorkspaceGroup(row,group)).map(idOf).toSet();
    final data=widget.data,query=widget.query,filter=widget.filter;
    final members = data.members.where((m) => (group==null||scoped.contains(m.user.id)) && m.matches(query) &&
      (filter == 'All' || (filter == 'Submitted today' && m.submittedToday) ||
      (filter == 'No entry today' && !m.submittedToday))).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextFormField(initialValue: query, onChanged: widget.onQuery,
        decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'Find a devotee')),
      const SizedBox(height: 8),
      Wrap(spacing: 6, runSpacing: 4, children: [
        for (final option in ['All', 'Submitted today', 'No entry today'])
          ChoiceChip(label: Text(option), selected: option == filter, onSelected: (_) => widget.onFilter(option)),
      ]),
      const SizedBox(height: 8),
      if(canFilter)...[
        if(loaded!=null)DropdownButtonFormField<String>(
          initialValue:groups.any((g)=>idOf(g)==group)?group:'all',isExpanded:true,
          decoration:const InputDecoration(labelText:'Bhakti Steps group'),
          items:[const DropdownMenuItem(value:'all',child:Text('All groups')),
            for(final g in groups)DropdownMenuItem(value:idOf(g),child:Text(g['name'].toString(),overflow:TextOverflow.ellipsis))],
          onChanged:(value)=>setState(()=>group=value=='all'?null:value),
        )else if(directory?.hasError==true)TextButton.icon(onPressed:()=>ref.invalidate(workspaceProvider((actorId:actor!.id,resource:'directory'))),icon:const Icon(Icons.refresh),label:const Text('Group list unavailable · Retry')),
        const SizedBox(height:8),
      ],
      Text('${members.length} of ${data.members.length} active devotees'),
      const SizedBox(height: 8),
      if (members.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16),
        child: Text('No matching devotees.'))),
      for (final member in members) Padding(padding: const EdgeInsets.only(bottom: 8),
        child: Card(margin: EdgeInsets.zero, child: ListTile(
          leading: CircleAvatar(backgroundColor: context.palette.primarySoft,
            child: Icon(Icons.person_outline, color: context.palette.primary)),
          title: Text(member.user.fullName, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if ((member.user.email ?? '').isNotEmpty) Text(member.user.email!),
            if ((member.user.phone ?? '').isNotEmpty) Text(member.user.phone!),
            const SizedBox(height: 4),
            Text(member.submittedToday ? 'Submitted today' : 'No entry today'),
            Text('${member.totals.submitted} recorded days · last ${member.lastRecordedDay ?? 'not recorded in period'}'),
          ]),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => widget.onMember(member),
        )),
      ),
    ]);
  }
}
