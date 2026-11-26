<#  MuMuPlayer de-bloat — ANDROID home-screen ads
    Disables the in-Android ad widgets + ad tracker served by com.mumu.store.
    Applies to EVERY running MuMu instance (ports are auto-detected).
    Requires at least one emulator to be RUNNING. Re-run after a MuMu update or
    an instance reset if the "Ad" banner / "Games for you" widgets return.
#>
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
  "com.mumu.store/com.mumu.store.widget.appWidgetProvider.AdBannerWidgetProvider",      # "Ad" banner
  "com.mumu.store/com.mumu.store.widget.appWidgetProvider.DailyDiscoveryWidgetProvider", # "Games for you"
  "com.mumu.store/com.mumu.store.track.AdTrackingReceiver"                               # ad tracking
)
# Also disable the OAID advertising-ID provider (set $false to keep it)
$disableOaid = $true

# Auto-detect every RUNNING instance (ports differ per instance: 16384, 16416, ...)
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

    foreach ($c in $comps) {
        Write-Host (& $adb -s $dev shell pm disable $c)
    }
    if ($disableOaid) { Write-Host (& $adb -s $dev shell pm disable-user --user 0 com.nemu.oaidmanager) }
    # Game accelerator + app cloner (MuMu bloat; disabling the cloner removes multi-app cloning)
    Write-Host (& $adb -s $dev shell pm disable-user --user 0 com.mumu.acc)
    Write-Host (& $adb -s $dev shell pm disable-user --user 0 com.netease.mumu.cloner)
    # Whole MuMu store: its launcher popup ad (PopupAdWindow) is not a component, so it cannot be disabled on its own
    Write-Host (& $adb -s $dev shell pm disable-user --user 0 com.mumu.store)
    # Hiding it also removes the launcher "Search games" bar (the launcher only builds the bar if it can find the store)
    Write-Host (& $adb -s $dev shell pm hide com.mumu.store)
    & $adb -s $dev shell am force-stop com.mumu.store

    & $adb -s $dev shell am force-stop app.lawnchair
    & $adb -s $dev shell input keyevent KEYCODE_HOME
}
# Android saves package state on a delay; a restart right after this would lose the change
Write-Host "`nWaiting 20s for Android to save the change..."
Start-Sleep 20
Write-Host "`nAndroid home-screen ads disabled." -ForegroundColor Green
Read-Host "Press Enter to close"
