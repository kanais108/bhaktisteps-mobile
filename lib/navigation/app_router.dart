import 'package:flutter/material.dart';
import '../core/theme/app_palette.dart';
import 'package:flutter/services.dart';
import '../core/constants/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/attendance/attendance_screen.dart';
import '../features/events/events_screen.dart';
import '../features/home/home_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/sadhana/sadhana_screen.dart';
import '../features/users/user_selector_screen.dart';
import '../features/users/user_session_provider.dart';
import '../core/notifications/notification_service.dart';
import '../data/services/api_service.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (context, state) => const SessionGate()),
    ],
  );
});

enum AppTab { home, events, attendance, sadhana, profile }

class SessionGate extends ConsumerWidget {
  const SessionGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedUser = ref.watch(selectedUserProvider);

    if (selectedUser == null) {
      return const UserSelectorScreen();
    }

    return MainScreen(user: selectedUser);
  }
}

class MainScreen extends StatefulWidget {
  final AppUser user;
  final AppTab initialTab;

  const MainScreen({
    super.key,
    required this.user,
    this.initialTab = AppTab.home,
  });

  static _MainScreenState? of(BuildContext context) {
    return context.findAncestorStateOfType<_MainScreenState>();
  }

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {

  static const Color textMuted = AppColors.textSecondary;

  int index = 0;

  @override
  void initState() {
    super.initState();

    final targetIndex = visibleTabs.indexOf(widget.initialTab);
    index = targetIndex == -1 ? 0 : targetIndex;

    final notificationService = NotificationService(ApiService());

    notificationService.listenToNotifications(context);
    notificationService.handleNotificationTap(user: widget.user);
    notificationService.handleInitialNotification(user: widget.user);
  }

  List<AppTab> get visibleTabs {
    final role = widget.user.role;

    final isLeader =
        role == 'SUPER_ADMIN' ||
        role == 'CIRCLE_LEADER' ||
        role == 'SECTOR_LEADER' ||
        role == 'SERVANT_LEADER';

    if (isLeader) {
      return const [
        AppTab.home,
        AppTab.events,
        AppTab.attendance,
        AppTab.sadhana,
        AppTab.profile,
      ];
    }

    return const [AppTab.home, AppTab.events, AppTab.sadhana, AppTab.profile];
  }

  void changeTab(int newIndex) {
    setState(() {
      index = newIndex;
    });
  }

  void goToTab(AppTab tab) {
    final targetIndex = visibleTabs.indexOf(tab);
    if (targetIndex != -1) {
      setState(() {
        index = targetIndex;
      });
    }
  }

  IconData _iconForTab(AppTab tab, bool selected) {
    switch (tab) {
      case AppTab.home:
        return selected ? Icons.home_rounded : Icons.home_outlined;
      case AppTab.events:
        return selected ? Icons.event_rounded : Icons.event_outlined;
      case AppTab.attendance:
        return selected ? Icons.fact_check_rounded : Icons.fact_check_outlined;
      case AppTab.sadhana:
        return selected
            ? Icons.self_improvement_rounded
            : Icons.self_improvement_outlined;
      case AppTab.profile:
        return selected ? Icons.person_rounded : Icons.person_outline_rounded;
    }
  }

  String _labelForTab(AppTab tab) {
    switch (tab) {
      case AppTab.home:
        return 'Home';
      case AppTab.events:
        return 'Events';
      case AppTab.attendance:
        return 'Attendance';
      case AppTab.sadhana:
        return 'Sadhana';
      case AppTab.profile:
        return 'Profile';
    }
  }

  Widget _screenForTab(AppTab tab) {
    switch (tab) {
      case AppTab.home:
        return const HomeScreen();
      case AppTab.events:
        return const EventsScreen();
      case AppTab.attendance:
        return const AttendanceScreen();
      case AppTab.sadhana:
        return const SadhanaScreen();
      case AppTab.profile:
        return const ProfileScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = visibleTabs;

    if (index >= tabs.length) {
      index = 0;
    }

    return Scaffold(
      body: _screenForTab(tabs[index]),
      bottomNavigationBar: DecoratedBox(
        decoration:const BoxDecoration(
          color:Colors.white,
          border:Border(top:BorderSide(color:AppColors.border)),
        ),
        child:SafeArea(
          top:false,
          child:Padding(
            padding:const EdgeInsets.fromLTRB(8,6,8,4),
            child:Row(children:List.generate(tabs.length,(tabIndex){
              final tab=tabs[tabIndex],selected=index==tabIndex;
              void activate(){if(index!=tabIndex){HapticFeedback.selectionClick();changeTab(tabIndex);}}
              return Expanded(child:Semantics(
                button:true,selected:selected,label:_labelForTab(tab),excludeSemantics:true,onTap:activate,
                child:Material(
                  color:Colors.transparent,
                  child:InkWell(
                    borderRadius:BorderRadius.circular(16),
                    onTap:activate,
                    child:Padding(
                      padding:const EdgeInsets.symmetric(horizontal:2,vertical:5),
                      child:Column(mainAxisSize:MainAxisSize.min,children:[
                        AnimatedContainer(
                          duration:MediaQuery.disableAnimationsOf(context)?Duration.zero:const Duration(milliseconds:180),
                          padding:const EdgeInsets.symmetric(horizontal:13,vertical:5),
                          decoration:BoxDecoration(
                            color:selected?context.palette.primarySoft:Colors.transparent,
                            borderRadius:BorderRadius.circular(18),
                          ),
                          child:AnimatedScale(
                            scale:selected?1.06:1.0,
                            duration:MediaQuery.disableAnimationsOf(context)?Duration.zero:const Duration(milliseconds:180),
                            curve:Curves.easeOutCubic,
                            child:Icon(_iconForTab(tab,selected),color:selected?context.palette.primary:textMuted,size:24),
                          ),
                        ),
                        const SizedBox(height:4),
                        FittedBox(fit:BoxFit.scaleDown,child:Text(_labelForTab(tab),
                          maxLines:1,style:TextStyle(
                            fontSize:11,fontWeight:selected?FontWeight.w800:FontWeight.w600,
                            color:selected?context.palette.primary:textMuted,
                          ))),
                      ]),
                    ),
                  ),
                ),
              ));
            })),
          ),
        ),
      ),
    );
  }
}
