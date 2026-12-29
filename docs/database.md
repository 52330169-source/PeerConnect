# PeerConnect database

Files: [`../database/schema.sql`](../database/schema.sql) then [`../database/seed.sql`](../database/seed.sql).

## Relationships

| Parent | Child | Meaning |
|---|---|---|
| users | auth_tokens | a user's 24-hour sessions |
| users, subjects | tutor_subjects | which subjects a tutor offers |
| tutor_subjects | availability_slots | a slot's (tutor, subject) pair |
| rooms | availability_slots | where the session happens |
| availability_slots, users | reservations | who booked which session |
| users, availability_slots | user_time_claims | a person's busy time |
| rooms, availability_slots | room_time_claims | a room's busy time |
| users, availability_slots | reminder_log | reminders already sent |

`email_verifications`, `captcha_challenges` and `rate_limit_events` stand alone.
`v_top_helpers` is a view for the admin chart.

## Who enforces each rule

| Rule | Database | PHP API |
|---|---|---|
| No overlapping tutor slots | `user_time_claims` primary key | friendly error message |
| No overlapping reservations, including tutor/student clashes | same key | friendly error message |
| No room double-booking | `room_time_claims` primary key | friendly error message |
| Seats never exceed slot capacity | `chk_slots_not_overbooked` | guarded `UPDATE` |
| Slot capacity never exceeds room capacity | no (spans two tables) | **must check** |
| Tutor offers the subject | foreign key | also checks `is_active` and `is_tutor` |
| Slot is in the future, booking before start | no | **must check** |

## Transaction recipes

Slot create, change and remove are in `api/src/scheduling.php` and
`api/public/tutor/`. Reserving and cancelling are in `api/public/student/`.

Each recipe runs in ONE transaction. Any error means roll back.

**Create a slot**
1. `SELECT ... FROM rooms WHERE id = ? FOR UPDATE`; check active and capacity.
2. Insert the slot.
3. Insert one `room_time_claims` and one `user_time_claims` ('tutoring') row per 15-minute block.
4. A duplicate-key error (MySQL 1062) means the room or the tutor is busy.

**Reserve a seat**
1. Take a seat:
   `UPDATE availability_slots SET reserved_count = reserved_count + 1
    WHERE id = ? AND status = 'open' AND start_at > UTC_TIMESTAMP() AND reserved_count < capacity`.
   If no row changed, the slot is full or closed.
2. Insert the reservation (or set a cancelled one back to 'booked').
   If it is already 'booked', roll back.
3. Insert the student's 'attending' claims. A duplicate key means a time clash.

**Cancel a reservation** (all four steps succeed together or none do)
1. Lock the slot first, the same order as reserving:
   `SELECT id FROM availability_slots WHERE id = ? AND start_at > UTC_TIMESTAMP() FOR UPDATE`.
2. `UPDATE reservations SET status = 'cancelled', cancelled_at = UTC_TIMESTAMP()
    WHERE slot_id = ? AND student_id = ? AND status = 'booked'`.
   If no row changed, roll back. This stops a double tap freeing two seats.
3. `UPDATE availability_slots SET reserved_count = reserved_count - 1 WHERE id = ?`.
4. `DELETE FROM user_time_claims WHERE slot_id = ? AND user_id = ? AND purpose = 'attending'`.

**Remove a slot** (only when nobody is booked)
1. `SELECT reserved_count, tutor_id FROM availability_slots WHERE id = ? FOR UPDATE`;
   check the owner and that the count is 0.
2. `DELETE FROM user_time_claims WHERE slot_id = ?`.
3. `DELETE FROM room_time_claims WHERE slot_id = ?`.
4. `UPDATE availability_slots SET status = 'cancelled' WHERE id = ?`.

Slots are cancelled, not deleted, so old reservation rows keep their history.

**Change a slot** (only when nobody is booked): lock it as above, delete its
claims, update it, insert the new claims. A duplicate key rolls everything back,
so the old time is kept.

A deadlock error (MySQL 1213) is rare and safe to retry once.

After any test of these, run [`../database/checks.sql`](../database/checks.sql):
every query in it must return no rows.

## The 15-minute rule

Sessions start and end on quarter hours (:00, :15, :30, :45) and last from
30 minutes to 3 hours. Each one claims its time in 15-minute blocks, which is
how the database can reject overlaps. `10:05` is rejected. The app must offer
only quarter-hour times, and the API must check them again.

## Creating the first admin

1. Register in the app with your own email and password (works after Phase 1B).
2. In your host's database panel run, with your address:

```sql
UPDATE users SET role = 'admin', is_tutor = 0 WHERE email = 'you@example.com';
```

Do this before using that account as a tutor.
