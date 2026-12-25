# Flash ColorOS 17 (venus) build: boot chain + super + data wipe. Serial-guarded.
param(
    [string]$Serial = '29d65004',
    [string]$Work = '\\wsl.localhost\Debian\work',
    [string]$Super = 'D:\Xiaomi11\cos17\cos17_super.img',
    [switch]$Wipe = $true,
    [switch]$Reboot = $true
)
$ErrorActionPreference = 'Continue'
$root = 'D:\Xiaomi11\mi11-work'
$fb = Join-Path $root 'tools\platform-tools\fastboot.exe'
$adb = Join-Path $root 'tools\platform-tools\adb.exe'
$log = Join-Path $root 'build\flash_cos17.log'
Set-Content $log '' -Encoding UTF8
function Say($m) { $t = (Get-Date).ToString('HH:mm:ss'); $l = "[$t] $m"; Write-Host $l; Add-Content $log $l -Encoding UTF8 }
function FB([string[]]$a) {
    & $fb -s $Serial @a 2>&1 | ForEach-Object { if ("$_" -match '\S') { Say "$_" } }
    return $LASTEXITCODE
}

Say '=== wait fastboot ==='
$ok = $false
for ($i = 0; $i -lt 120; $i++) {
    $d = (& $fb devices 2>&1) -join ' '
    if ($d -match ('(?m)^' + [regex]::Escape($Serial) + '\s+fastboot')) { $ok = $true; break }
    Start-Sleep -Seconds 2
}
if (-not $ok) { Say 'device not in fastboot'; exit 1 }
Say "device $Serial ready"

Say '=== set_active a ==='
[void](FB @('set_active', 'a'))

$files = @(
    @('boot_a', "$Work\base\img\boot-510.img"),
    @('vendor_boot_a', "$Work\base\img\vendor_boot-erofs.img"),
    @('dtbo_a', "$Work\base\img\dtbo.img")
)
foreach ($f in $files) {
    if (-not (Test-Path $f[1])) { Say "MISSING $($f[1])"; exit 2 }
    Say "flash $($f[0])"
    [void](FB @('flash', $f[0], $f[1]))
}

Say '=== vbmeta (disable verity/verification) ==='
$vbm = "$Work\base\img\vbmeta.img"
foreach ($p in 'vbmeta_a', 'vbmeta_b') {
    [void](FB @('--disable-verity', '--disable-verification', 'flash', $p, $vbm))
}
$vbs = 'D:\Xiaomi11\mi11-work\overlay\v04\vbmeta_system.img'
foreach ($p in 'vbmeta_system_a', 'vbmeta_system_b') {
    if (Test-Path $vbs) { [void](FB @('--disable-verity', '--disable-verification', 'flash', $p, $vbs)) }
}

Say '=== erase misc ==='
[void](FB @('erase', 'misc'))

Say "=== flash super ($Super) ==="
$rc = FB @('flash', 'super', $Super)
if ($rc -ne 0) { Say 'SUPER FLASH FAILED'; exit 3 }

if ($Wipe) {
    Say '=== wipe userdata/metadata ==='
    [void](FB @('erase', 'userdata'))
    [void](FB @('erase', 'metadata'))
}

Say '=== set_active a ==='
[void](FB @('set_active', 'a'))

if ($Reboot) {
    Say '=== reboot ==='
    [void](FB @('reboot'))
    Say 'waiting for adb (8 min)'
    for ($i = 0; $i -lt 96; $i++) {
        if ((((& $adb devices 2>&1) -join ' ')) -match '\tdevice') { Say 'adb connected'; break }
        Start-Sleep -Seconds 5
    }
}
Say 'DONE'
