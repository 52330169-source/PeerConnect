# Builds the folder to upload to the online host, in dist\server.
# Nothing is uploaded, and no password or config.php is ever included.
#
#   .\scripts\build-deploy.ps1 -ApiUrl https://your-site.example.com/
param([Parameter(Mandatory)][string]$ApiUrl)

$ErrorActionPreference = 'Stop'
if ($ApiUrl -notmatch '^https://[^/?#]+/$') {
    throw 'Give the site address as https://name/ (HTTPS, ending in a slash).'
}
$project = Split-Path $PSScriptRoot -Parent
. "$PSScriptRoot\android-env.ps1" | Out-Null

Push-Location "$project\app"
try {
    # The web app is served from /app/ on the same site, so no CORS is needed.
    # Flutter writes notes to stderr; only its exit code means failure.
    $ErrorActionPreference = 'Continue'
    flutter build web --release --no-web-resources-cdn --no-wasm-dry-run --base-href /app/ "--dart-define=API_BASE_URL=$ApiUrl"
    if ($LASTEXITCODE -ne 0) { throw 'The web build failed.' }
    $ErrorActionPreference = 'Stop'
}
finally { Pop-Location }

$out = "$project\dist\server"
if (Test-Path $out) { Remove-Item $out -Recurse -Force }
New-Item -ItemType Directory "$out\public_html\app", "$out\database" | Out-Null

Copy-Item "$project\api\public\*" "$out\public_html" -Recurse
Copy-Item "$project\app\build\web\*" "$out\public_html\app" -Recurse
foreach ($folder in 'src', 'cron', 'tools') {
    Copy-Item "$project\api\$folder" "$out\$folder" -Recurse
    # Extra safety in case the host's layout puts these inside the web root.
    Set-Content "$out\$folder\.htaccess" 'Require all denied' -Encoding ascii
}
Copy-Item "$project\api\config.example.php" $out
Copy-Item "$project\database\schema.sql", "$project\database\seed.sql", "$project\database\checks.sql" "$out\database"

Set-Content "$out\public_html\.htaccess" -Encoding ascii -Value @'
Options -Indexes
# Some hosts drop the login header before PHP sees it.
SetEnvIf Authorization "(.+)" HTTP_AUTHORIZATION=$1
'@

if (Get-ChildItem $out -Recurse -Filter config.php | Where-Object { $_.Directory.Name -ne 'src' }) {
    throw 'A private config.php ended up in the package.'
}
"Package ready in $out"
