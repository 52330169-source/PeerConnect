import '../models/admin.dart';
import 'api_service.dart';

/// Admin requests to the PHP API. The server checks the admin role each time.
class AdminService extends ApiService {
  AdminService(super.api, super.session);

  Future<List<DirectoryTutor>> tutors() async {
    final reply = await get('admin/tutors.php');
    return ApiService.read(
      () => ApiService.list(
        reply['tutors'],
        (json) => DirectoryTutor(
          name: json['name'] as String,
          email: json['email'] as String,
          bio: json['bio'] as String,
          subjects: (json['subjects'] as List).cast<String>(),
          sessions: ApiService.list(json['sessions'], DeclaredSession.fromJson),
        ),
      ),
    );
  }

  /// [view] is "all", "active" or "history". [from] and [to] limit the start.
  Future<ReservationPage> reservations({
    String view = 'all',
    int? subjectId,
    int? roomId,
    DateTime? from,
    DateTime? to,
    int offset = 0,
  }) async {
    final reply = await get(
      ApiService.withQuery('admin/reservations.php', {
        'view': view,
        'subject_id': subjectId,
        'room_id': roomId,
        'from': from == null ? null : ApiService.utcText(from),
        'to': to == null ? null : ApiService.utcText(to),
        'offset': offset == 0 ? null : offset,
      }),
    );
    return ApiService.read(
      () => ReservationPage(
        reservations: ApiService.list(
          reply['reservations'],
          AdminReservation.fromJson,
        ),
        hasMore: reply['has_more'] == true,
        subjects: ApiService.list(reply['subjects'], NamedId.fromJson),
        rooms: ApiService.list(reply['rooms'], NamedId.fromJson),
      ),
    );
  }

  Future<Analytics> analytics() async {
    final reply = await get('admin/analytics.php');
    return ApiService.read(
      () => Analytics(
        helpers: ApiService.list(reply['helpers'], Helper.fromJson),
        subjects: ApiService.list(
          reply['subjects'],
          (json) => (json['name'] as String, json['students_helped'] as int),
        ),
      ),
    );
  }
}
