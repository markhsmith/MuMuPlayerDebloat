<#  Revert: re-enable the in-Android ad widgets + tracker on every RUNNING instance. #>
param([string]$MuMuDir)   # optional; auto-detected from the uninstall registry key
if (-not $MuMuDir) {
    $MuMuDir = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\MuMuPlayerGlobal' -ErrorAction SilentlyContinue).InstallLocation
}
if (-not $MuMuDir) { $MuMuDir = "$env:ProgramFiles\Netease\MuMuPlayer" }
$adb  = Join-Path $MuMuDir 'nx_main\adb.exe'
$mgr  = Join-Path $MuMuDir 'nx_main\MuMuManager.exe'
if (-not (Test-Path $mgr)) {
    Write-Host "MuMuManager.exe not found under $MuMuDir. Pass -MuMuDir <install folder>." -ForegroundColor Red
    Read-Host "Press Enter to close"; exit 1
}
$comps = @(
  "com.mumu.store/com.mumu.store.widget.appWidgetProvider.AdBannerWidgetProvider",
  "com.mumu.store/com.mumu.store.widget.appWidgetProvider.DailyDiscoveryWidgetProvider",
  "com.mumu.store/com.mumu.store.track.AdTrackingReceiver"
)
$devs = @((& $mgr info -v all | ConvertFrom-Json).PSObject.Properties.Value |
          Where-Object { $_.is_android_started -and $_.adb_port } |
          ForEach-Object { "$($_.adb_host_ip):$($_.adb_port)" })
if (-not $devs) {
    Write-Host "No running MuMu instance found. Start one first." -ForegroundColor Red
    Read-Host "Press Enter to close"; exit 1
}
foreach ($dev in $devs) {
    Write-Host "`n=== $dev ===" -ForegroundColor Cyan
    & $adb connect $dev | Out-Null
    & $adb -s $dev root | Out-Null
    Start-Sleep 2
    & $adb connect $dev | Out-Null
    Write-Host (& $adb -s $dev shell pm unhide com.mumu.store)
    Write-Host (& $adb -s $dev shell pm enable com.mumu.store)
    foreach ($c in $comps) { Write-Host (& $adb -s $dev shell pm enable $c) }
    & $adb -s $dev shell pm enable com.nemu.oaidmanager 2>$null
    Write-Host (& $adb -s $dev shell pm enable com.mumu.acc)
    Write-Host (& $adb -s $dev shell pm enable com.netease.mumu.cloner)
    & $adb -s $dev shell am force-stop app.lawnchair
    & $adb -s $dev shell input keyevent KEYCODE_HOME
}
# Android saves package state on a delay; a restart right after this would lose the change
Write-Host "`nWaiting 20s for Android to save the change..."
Start-Sleep 20
Write-Host "`nRe-enabled. Widgets reappear after re-adding them from the launcher." -ForegroundColor Green
Read-Host "Press Enter to close"
