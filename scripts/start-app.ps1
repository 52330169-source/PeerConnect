# Opens PeerConnect in Chrome. Start Apache and MySQL in XAMPP first.
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent

try { $health = Invoke-RestMethod 'http://127.0.0.1/peerconnect/health.php' -TimeoutSec 10 } catch { $health = $null }
if ($health.database -ne 'connected') {
    Write-Host 'The API or database is not running. In D:\xampp\xampp-control.exe, start Apache and MySQL.'
    exit 1
}

# Keeps Flutter's caches where this PC has room for them, if that drive exists.
if (Test-Path 'D:\AndroidBuild') { . "$PSScriptRoot\android-env.ps1" *> $null }
Set-Location "$project\app"
$ErrorActionPreference = 'Continue'
flutter run -d chrome --web-hostname=localhost --web-port=5050 --dart-define-from-file=config/api.web.example.json
