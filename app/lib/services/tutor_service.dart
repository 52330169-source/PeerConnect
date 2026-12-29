import '../models/tutoring.dart';
import 'api_service.dart';

/// Tutor requests to the PHP API.
class TutorService extends ApiService {
  TutorService(super.api, super.session);

  Future<TutorProfile> profile() async {
    final reply = await get('tutor/profile.php');
    return ApiService.read(
      () => TutorProfile(
        isTutor: reply['is_tutor'] == true,
        bio: reply['bio'] as String,
        subjects: ApiService.list(reply['subjects'], Subject.fromJson),
      ),
    );
  }

  /// Registers as a tutor, or updates the subjects and introduction.
  Future<void> saveProfile(Set<int> subjectIds, String bio) => post(
    'tutor/profile.php',
    {'subject_ids': subjectIds.toList(), 'bio': bio.trim()},
  );

  /// With a time, each room also says whether it is free then.
  Future<SlotOptions> options({
    DateTime? start,
    DateTime? end,
    int? slotId,
  }) async {
    final reply = await get(
      ApiService.withQuery('tutor/options.php', {
        'start': start == null ? null : ApiService.utcText(start),
        'end': end == null ? null : ApiService.utcText(end),
        'slot': slotId,
      }),
    );
    return ApiService.read(
      () => SlotOptions(
        subjects: ApiService.list(reply['subjects'], Subject.fromJson),
        rooms: ApiService.list(reply['rooms'], Room.fromJson),
      ),
    );
  }

  Future<List<TutorSlot>> slots() async {
    final reply = await get('tutor/slots.php');
    return ApiService.read(
      () => ApiService.list(reply['slots'], TutorSlot.fromJson),
    );
  }

  /// Creates a session, or changes the one named by [id].
  Future<void> saveSlot({
    int? id,
    required int subjectId,
    required int roomId,
    required DateTime start,
    required DateTime end,
    required int capacity,
  }) => post('tutor/slot_save.php', {
    'id': ?id,
    'subject_id': subjectId,
    'room_id': roomId,
    'start_at': ApiService.utcText(start),
    'end_at': ApiService.utcText(end),
    'capacity': capacity,
  });

  Future<void> removeSlot(int id) => post('tutor/slot_remove.php', {'id': id});
}
