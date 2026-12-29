# Creates (or removes) the Windows task that sends due reminders every 5 minutes.
# It runs only while you are signed in; Apache is not needed, MariaDB is.
#
#   .\scripts\reminder-task.ps1            create or update the task
#   .\scripts\reminder-task.ps1 -Remove    delete it
param([switch]$Remove, [string]$Php = 'D:\xampp\php\php-win.exe')

$ErrorActionPreference = 'Stop'
$name = 'PeerConnect reminders'
if ($Remove) {
    Unregister-ScheduledTask -TaskName $name -Confirm:$false
    "Removed '$name'."
    return
}
$script = Join-Path (Split-Path $PSScriptRoot -Parent) 'api\cron\send_reminders.php'
if (-not (Test-Path $Php) -or -not (Test-Path $script)) { throw 'PHP or the reminder script was not found.' }

# php-win.exe runs without opening a console window.
$action = New-ScheduledTaskAction -Execute $Php -Argument "`"$script`" --log"
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).Date -RepetitionInterval (New-TimeSpan -Minutes 5)
$settings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -StartWhenAvailable `
    -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 4)
$user = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Limited
Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger -Settings $settings `
    -Principal $user -Description 'PeerConnect one-hour email reminders' -Force | Out-Null
"'$name' runs every 5 minutes. Results: logs\reminders.log"
