# Starting and stopping PeerConnect

Run these from the project folder.

## Start

1. Open `D:\xampp\xampp-control.exe`; click **Start** next to **Apache** and
   **MySQL**.
2. Run:

   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts\start-app.ps1
   ```
3. Wait about a minute for Chrome to open `http://localhost:5050`.

## Safe shutdown

1. In the app's terminal press **q** (closes the app).
2. Close the database with this command, and only this:

   ```powershell
   D:\xampp\mysql\bin\mysqladmin.exe -u root -h 127.0.0.1 shutdown
   ```
3. In the XAMPP Control Panel click **Stop** next to **Apache** only.
4. Then shut down the computer as usual.

Never use `mysql_stop.bat`, the Control Panel's MySQL **Stop** button or Task
Manager to end MariaDB: they can damage tables.

## Email reminders

A Windows task, **PeerConnect reminders**, runs every 5 minutes. Reminders are
sent only while **all** of these are true:

- the computer is on, awake and you are signed in to Windows;
- MariaDB is running (Apache and the app are not needed);
- the computer has internet access, to reach Gmail.

A reminder missed for the whole hour before a session is not sent afterwards.
Demo accounts and example/test addresses are never emailed.

```powershell
Get-Content logs\reminders.log -Tail 5
```

With MariaDB stopped, the log records an error each time; that is harmless. To
pause, resume or delete the task:

```powershell
Disable-ScheduledTask -TaskName 'PeerConnect reminders'
```

```powershell
Enable-ScheduledTask -TaskName 'PeerConnect reminders'
```

```powershell
powershell -ExecutionPolicy Bypass -File scripts\reminder-task.ps1 -Remove
```

To create it again (for example after moving the project), run the same script
without `-Remove`.

## Before a demonstration

- Create new sessions in the app: the sample sessions have fixed dates that
  pass. The seeded demo users cannot log in.
- To show a reminder, book a session that starts 20 to 55 minutes from now.
