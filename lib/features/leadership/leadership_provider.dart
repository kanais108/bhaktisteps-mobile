import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/services/api_service.dart';
import '../users/user_session_provider.dart';
import 'leadership_models.dart';

typedef LeadershipRequest = ({String actorId, String day, int days});

final leadershipOverviewProvider = FutureProvider.autoDispose.family<LeadershipOverview, LeadershipRequest>(
  (ref, request) async {
    final actor = ref.watch(selectedUserProvider);
    if (actor == null || !actor.isLeader || actor.id != request.actorId) {
      throw StateError('Leadership access required');
    }
    final token = CancelToken();
    ref.onDispose(() => token.cancel());
    final result = await ref.read(apiServiceProvider).dio.get(
      '/sadhana/leadership/overview',
      queryParameters: {'day': request.day, 'days': request.days},
      cancelToken: token,
    );
    return LeadershipOverview.fromJson(Map<String, dynamic>.from(result.data as Map),
      request.day, request.days);
  },
  retry: (_, __) => null,
);
