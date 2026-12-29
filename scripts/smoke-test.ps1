# Read-only checks of a running PeerConnect API. Changes no accounts or data.
#
#   .\scripts\smoke-test.ps1 -BaseUrl https://your-site.example.com/
param([Parameter(Mandatory)][string]$BaseUrl)

$base = $BaseUrl.TrimEnd('/') + '/'
$online = $base.StartsWith('https://')
$script:failed = 0

function Test-Url([string]$What, [string]$Url, [string[]]$Expected, [string]$Contains = '') {
    $body = curl.exe -s --max-time 20 -w "`n%{http_code}" $Url
    $lines = @($body)
    $code = $lines[-1]
    $text = ($lines[0..($lines.Count - 2)]) -join "`n"
    $ok = ($Expected -contains $code) -and ($Contains -eq '' -or $text.Contains($Contains))
    if (-not $ok) { $script:failed++ }
    '{0} {1} (HTTP {2})' -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $What, $code
}

Test-Url 'API reaches the database' "${base}health.php" '200' '"database":"connected"'
Test-Url 'CAPTCHA image is produced' "${base}auth/captcha.php" '200' '"captcha_id"'
Test-Url 'profile needs a login' "${base}auth/me.php" '401'
Test-Url 'admin data needs a login' "${base}admin/tutors.php" '401'
Test-Url 'private code is not served' "${base}src/database.php" '403', '404'
Test-Url 'settings are not served' "${base}config.php" '403', '404'
if ($online) {
    Test-Url 'the web app is served' "${base}app/" '200' 'PeerConnect'
    Test-Url 'plain HTTP is refused or redirected' ($base -replace '^https', 'http') '301', '302', '308', '403', '404', '000'
}

if ($script:failed) { "$script:failed check(s) failed."; exit 1 }
'All checks passed.'
