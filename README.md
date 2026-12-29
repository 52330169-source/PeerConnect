# PeerConnect

Peer Study & Tutoring Slot Reservation System (CSCI 410, Project 2, Version 1).

Students search for tutoring sessions and reserve seats, peer tutors publish
availability, and an administrator reviews activity. The server prevents
overlaps, double-booked rooms and over-capacity bookings.

| Folder | Contents |
|---|---|
| `app/` | Flutter app (runs in Chrome; Android project not yet built) |
| `api/` | PHP REST API |
| `database/` | `schema.sql`, `seed.sql`, integrity checks |
| `scripts/` | build the online package, check a deployment |
| `docs/` | design notes and guides |

## Status

Developed for Chrome only, against a local XAMPP server. **Not yet** hosted online, and
**not** deployed to a physical phone; Android notifications are not completed.
See [the status and testing report](docs/status.md).

## Guides

- [Local setup](docs/local-setup.md) and [email setup](docs/smtp-setup.md)
- [Manual test workflow](docs/testing.md)
- [Database design](docs/database.md) and [reminders](docs/reminders.md)
- [GitHub and online hosting](docs/deployment.md)

## Run locally

    cd app
    flutter run -d chrome --web-hostname=localhost --web-port=5050 --dart-define-from-file=config/api.web.example.json

    flutter analyze
    flutter test
