<#  MuMuPlayer de-bloat — APPLY ALL
    Re-applies: telemetry/ad hosts block, startup-ad suppression,
    remote-service disable, and login auto-start removal.
    Safe to run repeatedly. Re-run after a MuMu update if anything comes back.
#>

param(
    # Captured BEFORE elevation so the right profile is used even if UAC asks for a different admin account
    [string]$User    = $env:USERNAME,
    [string]$AppData = $env:APPDATA
)

# --- self-elevate ---
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
      ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File',"`"$PSCommandPath`"",'-User',"`"$User`"",'-AppData',"`"$AppData`""
    exit
}

$ErrorActionPreference = 'Continue'
$Here     = Split-Path -Parent $MyInvocation.MyCommand.Path
$Backup   = Join-Path $Here 'backup'
$AdDir    = "$AppData\Netease\MuMuPlayerGlobal\data\startupImage"
$HostsFile= "$env:windir\System32\drivers\etc\hosts"
$Marker0  = '# ===== MuMuPlayer ads + telemetry block (BEGIN) ====='
$Marker1  = '# ===== MuMuPlayer ads + telemetry block (END) ====='

Write-Host "`n[1/4] Hosts block (telemetry + ad CDN)..." -ForegroundColor Cyan
$block = @"
$Marker0
# Keeps api.mumuglobal.com / pro-api.mumuplayer.com reachable (login/store/updates).
0.0.0.0 sentry.netease.com
0.0.0.0 report-api.mumuplayer.com
0.0.0.0 report.mumu.nie.netease.com
0.0.0.0 event.sc.gearupportal.com
0.0.0.0 shence-api.mumu.163.com
0.0.0.0 fcount-api.webapp.163.com
0.0.0.0 fcount-api.webapp.easebar.com
0.0.0.0 api.mumu.nie.netease.com
0.0.0.0 api-event.nrd.nie.163.com
# If store thumbnails blank out, delete the next line:
0.0.0.0 mumu-global.fp.ps.easebar.com
# If account login gets flaky, delete the next line:
0.0.0.0 fp.ps.netease.com
$Marker1
"@
if (-not (Test-Path "$HostsFile.mumu-bak")) { Copy-Item $HostsFile "$HostsFile.mumu-bak" -Force }
$base = ''
if ((Test-Path $HostsFile) -and (Get-Item $HostsFile).Length -gt 0) { $base = [IO.File]::ReadAllText($HostsFile) }
elseif (Test-Path "$HostsFile.mumu-bak") { $base = [IO.File]::ReadAllText("$HostsFile.mumu-bak") }
$base = [regex]::Replace($base, "(?s)# ===== MuMuPlayer ads \+ telemetry block \(BEGIN\).*?\(END\) =====\r?\n?", "")
$new  = $base.TrimEnd() + "`r`n`r`n" + $block.TrimEnd() + "`r`n"
if ($new.Length -ge 100) { [IO.File]::WriteAllText($HostsFile, $new, [Text.Encoding]::ASCII); ipconfig /flushdns | Out-Null
    Write-Host "      done ($((Get-Item $HostsFile).Length) bytes)." -ForegroundColor Green }
else { Write-Host "      SKIPPED (assembled content too small)." -ForegroundColor Red }

Write-Host "[2/4] Startup-ad suppression..." -ForegroundColor Cyan
if (Test-Path $AdDir) {
    icacls $AdDir /remove:d $User | Out-Null          # clear any old deny first so we can edit
    # First run only: keep the original cache so revert-all.ps1 can restore it
    if (-not (Test-Path "$Backup\startupImage")) {
        New-Item -ItemType Directory -Force $Backup | Out-Null
        Copy-Item $AdDir "$Backup\startupImage" -Recurse -Force
    }
    Get-ChildItem $AdDir -Directory -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    attrib -R "$AdDir\imageManager.json" 2>$null
    '{ "info": [] }' | Set-Content "$AdDir\imageManager.json" -Encoding ascii
    attrib +R "$AdDir\imageManager.json"
    icacls $AdDir /deny "$($User):(OI)(CI)(WD,AD,WA)" | Out-Null
    Write-Host "      locked empty." -ForegroundColor Green
} else { Write-Host "      folder missing (created on next MuMu launch; re-run then)." -ForegroundColor Yellow }

Write-Host "[3/4] Disable remote background service..." -ForegroundColor Cyan
Stop-Service MuMuPlayerRemoteService -Force -ErrorAction SilentlyContinue
foreach ($n in 'MuMuPlayerRemoteBackend','MuMuPlayerRemoteHealthd','MuMuPlayerRemoteService') {
    Get-Process $n -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue }
Set-Service MuMuPlayerRemoteService -StartupType Disabled -ErrorAction SilentlyContinue
Write-Host "      $((Get-Service MuMuPlayerRemoteService).StartType)." -ForegroundColor Green

Write-Host "[4/4] Remove login auto-start..." -ForegroundColor Cyan
# Save the original command so revert-all.ps1 can restore it
$run = (Get-ItemProperty 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' -ErrorAction SilentlyContinue).MuMuPlayerGlobal
if ($run -and -not (Test-Path "$Backup\runkey_value.txt")) {
    New-Item -ItemType Directory -Force $Backup | Out-Null
    Set-Content "$Backup\runkey_value.txt" $run -Encoding utf8
}
Remove-ItemProperty 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' -Name MuMuPlayerGlobal -ErrorAction SilentlyContinue
Write-Host "      done." -ForegroundColor Green

Write-Host "`nAll applied. Press Enter to close." -ForegroundColor Green
Read-Host
