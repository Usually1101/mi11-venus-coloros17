# Push repo-c17 to GitHub via Contents API (empty repo -> first file creates the branch).
$ErrorActionPreference = 'Stop'
$token = (& gh auth token).Trim()
$H = @{ Authorization = "Bearer $token"; 'User-Agent' = 'gh-cli'; Accept = 'application/vnd.github+json' }
$owner = 'Usually1101'; $repoName = 'mi11-venus-coloros17'
$root = 'D:\Xiaomi11\mi11-work\repo-c17'
$base = "https://api.github.com/repos/$owner/$repoName"

$files = Get-ChildItem $root -Recurse -File | Where-Object { $_.FullName -notmatch '\\\.git\\' -and $_.Name -ne 'push_via_api.ps1' }
$first = $true
foreach ($f in $files) {
    $rel = ($f.FullName.Substring($root.Length + 1) -replace '\\', '/')
    $b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($f.FullName))
    $body = @{ message = 'Add ColorOS 17 port files'; content = $b64; branch = 'main' } | ConvertTo-Json -Compress
    try {
        $u = "$base/contents/" + ($rel -replace ' ', '%20')
        $r = Invoke-RestMethod -Uri $u -Headers $H -Method PUT -Body $body -ContentType 'application/json' -TimeoutSec 120
        Write-Output "OK  $rel"
    } catch {
        Write-Output "ERR $rel : $($_.Exception.Message)"
    }
}
