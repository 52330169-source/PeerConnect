<?php
declare(strict_types=1);

/*
 * GET:  the subject list, with the ones this user teaches.
 * POST: registers as a peer tutor, or updates subjects and introduction.
 */
require_once __DIR__ . '/../../src/scheduling.php';

start_endpoint('GET', 'POST');
$user = require_auth();
if ($user['role'] !== 'user') {
    send_error(403, 'An administrator account cannot be a peer tutor.', 'forbidden');
}
$userId = (int) $user['id'];

if ($_SERVER['REQUEST_METHOD'] === 'GET') {
    $query = db()->prepare(
        'SELECT s.id, s.code, s.name, COALESCE(t.is_active, 0) AS selected
         FROM subjects s
         LEFT JOIN tutor_subjects t ON t.subject_id = s.id AND t.tutor_id = ?
         WHERE s.is_active = 1 ORDER BY s.name'
    );
    $query->execute([$userId]);
    send_json(200, [
        'status' => 'ok',
        'is_tutor' => (int) $user['is_tutor'] === 1,
        'bio' => (string) $user['tutor_bio'],
        'subjects' => array_map(fn($row) => [
            'id' => (int) $row['id'],
            'code' => $row['code'],
            'name' => $row['name'],
            'selected' => (int) $row['selected'] === 1,
        ], $query->fetchAll()),
    ]);
}

$data = read_json_body();
$bio = input_string($data, 'bio');
$ids = $data['subject_ids'] ?? null;
if (!is_array($ids) || $ids === [] || count($ids) > 50 || array_filter($ids, fn($id) => !is_int($id))) {
    send_error(422, 'Choose at least one subject.', 'invalid_input', ['field' => 'subject_ids']);
}
$ids = array_values(array_unique($ids));
if (mb_strlen($bio) > 500) {
    send_error(422, 'Keep the introduction to 500 characters.', 'invalid_input', ['field' => 'bio']);
}

in_transaction(function (PDO $db) use ($userId, $ids, $bio): void {
    $db->prepare('SELECT id FROM users WHERE id = ? FOR UPDATE')->execute([$userId]);

    $marks = implode(',', array_fill(0, count($ids), '?'));
    $known = $db->prepare("SELECT COUNT(*) FROM subjects WHERE is_active = 1 AND id IN ($marks)");
    $known->execute($ids);
    if ((int) $known->fetchColumn() !== count($ids)) {
        throw new Refusal(422, 'One of the subjects is not available.', 'invalid_input', 'subject_ids');
    }

    // Lock this tutor's subjects, so no slot can be added for one meanwhile.
    $current = $db->prepare('SELECT subject_id FROM tutor_subjects WHERE tutor_id = ? AND is_active = 1 FOR UPDATE');
    $current->execute([$userId]);
    $dropped = array_diff(array_map('intval', $current->fetchAll(PDO::FETCH_COLUMN)), $ids);

    $upcoming = $db->prepare(
        "SELECT COUNT(*) FROM availability_slots
         WHERE tutor_id = ? AND subject_id = ? AND status = 'open' AND end_at > UTC_TIMESTAMP()"
    );
    $drop = $db->prepare('UPDATE tutor_subjects SET is_active = 0 WHERE tutor_id = ? AND subject_id = ?');
    foreach ($dropped as $subjectId) {
        $upcoming->execute([$userId, $subjectId]);
        if ((int) $upcoming->fetchColumn() > 0) {
            throw new Refusal(409, 'Remove your upcoming sessions for a subject before you stop teaching it.', 'subject_in_use', 'subject_ids');
        }
        $drop->execute([$userId, $subjectId]);
    }

    $add = $db->prepare(
        'INSERT INTO tutor_subjects (tutor_id, subject_id, is_active) VALUES (?, ?, 1)
         ON DUPLICATE KEY UPDATE is_active = 1'
    );
    foreach ($ids as $subjectId) {
        $add->execute([$userId, $subjectId]);
    }
    $db->prepare('UPDATE users SET is_tutor = 1, tutor_bio = ? WHERE id = ?')
        ->execute([$bio === '' ? null : $bio, $userId]);
});

send_json(200, ['status' => 'ok']);
