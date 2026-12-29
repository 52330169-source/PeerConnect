# Local development with XAMPP

Temporary, for development only. The final API and database must be hosted
online (see the specification).

Tested with XAMPP at `D:\xampp`: Apache 2.4.58, PHP 8.2.12, MariaDB 10.4.32.

## Start and stop

Start Apache and MySQL from `D:\xampp\xampp-control.exe`.

Stop MariaDB **only** with this command, which lets it close its files:

```
D:\xampp\mysql\bin\mysqladmin.exe -u root -h 127.0.0.1 shutdown
```

Do **not** use `mysql_stop.bat`: it force-kills the server (`taskkill /F`),
which can damage tables. Avoid the Control Panel's MySQL **Stop** button too,
as it has not been confirmed to shut down cleanly. Never end `mysqld.exe` from
Task Manager. Shut MariaDB down before turning off the PC.

## Backups

Backups live outside the repository, in `D:\PeerConnectBackups\`. Each folder
holds `peerconnect.sql` (the database) and `mariadb-data/` (a copy of the whole
data folder, taken while the server was stopped). Make a new one before any
schema change:

```
D:\xampp\mysql\bin\mysqldump.exe -u root -h 127.0.0.1 --single-transaction --routines --triggers --result-file=D:\PeerConnectBackups\peerconnect.sql peerconnect
```

To restore the dump, import it into an **empty** database. If MariaDB hangs or
will not start, do not repair or replace files on impulse: keep the data folder
as it is and investigate first.

Health check: <http://127.0.0.1/peerconnect/health.php>

## One-time setup

1. Listen on this computer only: `bind-address="127.0.0.1"` in `my.ini`,
   `Listen 127.0.0.1:80` in `httpd.conf`, `Listen 127.0.0.1:443` in
   `httpd-ssl.conf`.
2. In `my.ini` under `[mysqld]`: `innodb_flush_method=normal` and
   `innodb_use_native_aio=0` (works around a write hang seen on this PC).
3. Add `conf/extra/httpd-peerconnect.conf` (and `Include` it from `httpd.conf`):

   ```apache
   Alias /peerconnect "C:/path/to/PeerConnect/api/public"
   <Directory "C:/path/to/PeerConnect/api/public">
       Options -Indexes
       AllowOverride None
       Require local
   </Directory>
   ```
4. Create the database `peerconnect` (utf8mb4), import `database/schema.sql`,
   then `database/seed.sql`.
5. Create a database user with only `SELECT, INSERT, UPDATE, DELETE` on
   `peerconnect.*`, and give it a long random password.
6. Copy `api/config.example.php` to `api/config.php` and fill it in. Git ignores
   this file.

Copies of XAMPP's original config files are in
`D:\xampp\peerconnect-config-backup\`.

## Database tests

- `database/checks.sql`: every query must return no rows.
- `database/constraint_tests.sql`: run with `mysql --force`; all 8 statements
  must fail. It rolls back.

## Testing the app's connection

The welcome screen shows the server status; tap it to check again. To send a
real request from the tests, with no phone needed:

```
cd app
flutter test test/live --dart-define=API_BASE_URL=http://127.0.0.1/peerconnect/
```

## Running in Chrome

With Apache and MySQL started, from the `app` folder:

```
flutter run -d chrome --web-hostname=localhost --web-port=5050 --dart-define-from-file=config/api.web.example.json
```

The port matters: browsers block the app unless the API allows its exact origin.
In your private `api/config.php` this line allows it (never use `*`, and leave
it out on the online server):

```php
'allowed_origin' => 'http://localhost:5050',
```

## Connecting the app

| Where the app runs | Build setting file | Extra step |
|---|---|---|
| Android emulator | `config/api.emulator.example.json` | none |
| Phone on USB | `config/api.phone-usb.example.json` | `adb reverse tcp:8080 tcp:80` |
| Online (final) | your own `config/api.json` | none |

```
cd app
flutter run --dart-define-from-file=config/api.emulator.example.json
```

The phone uses port 8080 because Android does not allow forwarding port 80.
Run the `adb reverse` command again after reconnecting the cable.
