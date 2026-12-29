# PeerConnect: keep Android build files on D:.
#
# Load it into the current PowerShell window (note the leading dot):
#     . .\scripts\android-env.ps1
#
# It changes variables for THIS window only. Nothing in Windows is changed, so
# builds started elsewhere (another window, Android Studio) would use C: again.

$root = 'D:\AndroidBuild'

$env:GRADLE_USER_HOME = "$root\gradle"
$env:PUB_CACHE        = "$root\pub-cache"
$env:TEMP             = "$root\temp"
$env:TMP              = "$root\temp"

foreach ($dir in $env:GRADLE_USER_HOME, $env:PUB_CACHE, $env:TEMP) {
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
}

$freeC = (Get-PSDrive C).Free / 1GB
"Android build files go to $root"
"Free space: C: {0:N2} GB, D: {1:N1} GB" -f $freeC, ((Get-PSDrive D).Free / 1GB)
if ($freeC -lt 4.5) { Write-Warning 'C: is below 4.5 GB free. Do not build.' }

# Without these, a build would put files back on C:.
$ndk = "$env:LOCALAPPDATA\Android\Sdk\ndk\28.2.13676358\source.properties"
if (-not (Test-Path $ndk)) {
    Write-Warning 'NDK 28.2.13676358 is not installed. Do not build yet.'
}
$build = Join-Path $PSScriptRoot '..\app\build'
if (-not (Test-Path $build) -or (Get-Item $build -Force).LinkType -ne 'Junction') {
    Write-Warning 'app\build is not linked to D: (flutter clean removes the link).'
}
