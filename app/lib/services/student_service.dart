import '../models/booking.dart';
import '../models/tutoring.dart';
import 'api_service.dart';

/// Student requests to the PHP API.
class StudentService extends ApiService {
  StudentService(super.api, super.session);

  /// Sessions this student could book now. [from] and [to] are the preferred
  /// time window.
  Future<SearchResult> search({
    int? subjectId,
    DateTime? from,
    DateTime? to,
  }) async {
    final reply = await get(
      ApiService.withQuery('student/search.php', {
        'subject_id': subjectId,
        'from': from == null ? null : ApiService.utcText(from),
        'to': to == null ? null : ApiService.utcText(to),
      }),
    );
    return ApiService.read(
      () => SearchResult(
        subjects: ApiService.list(reply['subjects'], Subject.fromJson),
        sessions: ApiService.list(reply['sessions'], SessionOffer.fromJson),
      ),
    );
  }

  Future<SessionDetails> details(int slotId) async {
    final reply = await get('student/session.php?id=$slotId');
    return ApiService.read(() {
      final tutor = reply['tutor'] as Map<String, dynamic>;
      return SessionDetails(
        state:
            BookingState.values.asNameMap()[reply['state']] ??
            BookingState.started,
        session: SessionOffer.fromJson(
          reply['session'] as Map<String, dynamic>,
        ),
        tutorBio: tutor['bio'] as String,
        tutorSubjects: (tutor['subjects'] as List).cast<String>(),
      );
    });
  }

  Future<void> reserve(int slotId) =>
      post('student/reserve.php', {'slot_id': slotId});

  Future<void> cancel(int slotId) =>
      post('student/cancel.php', {'slot_id': slotId});

  Future<MyReservations> reservations() async {
    final reply = await get('student/reservations.php');
    return ApiService.read(
      () => MyReservations(
        upcoming: ApiService.list(reply['upcoming'], Reservation.fromJson),
        history: ApiService.list(reply['history'], Reservation.fromJson),
      ),
    );
  }
}
