<#  MuMuPlayer de-bloat — REVERT ALL
    Undoes everything apply-all.ps1 did and restores original state.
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
$Here      = Split-Path -Parent $MyInvocation.MyCommand.Path
$AdDir     = "$AppData\Netease\MuMuPlayerGlobal\data\startupImage"
$HostsFile = "$env:windir\System32\drivers\etc\hosts"

Write-Host "`n[1/4] Restore hosts file..." -ForegroundColor Cyan
if (Test-Path "$HostsFile.mumu-bak") {
    Copy-Item "$HostsFile.mumu-bak" $HostsFile -Force
    Write-Host "      restored from backup." -ForegroundColor Green
} else {
    $t = [IO.File]::ReadAllText($HostsFile)
    $t = [regex]::Replace($t, "(?s)# ===== MuMuPlayer ads \+ telemetry block \(BEGIN\).*?\(END\) =====\r?\n?", "")
    [IO.File]::WriteAllText($HostsFile, $t.TrimEnd() + "`r`n", [Text.Encoding]::ASCII)
    Write-Host "      block stripped." -ForegroundColor Green
}
ipconfig /flushdns | Out-Null

Write-Host "[2/4] Unlock startup-ad folder..." -ForegroundColor Cyan
if (Test-Path $AdDir) {
    icacls $AdDir /remove:d $User | Out-Null
    attrib -R "$AdDir\imageManager.json" 2>$null
    # Restore original cached campaigns if we saved them
    if (Test-Path "$Here\backup\startupImage") {
        Copy-Item "$Here\backup\startupImage\*" $AdDir -Recurse -Force
        Write-Host "      unlocked + original cache restored." -ForegroundColor Green
    } else { Write-Host "      unlocked (app will repopulate)." -ForegroundColor Green }
}

Write-Host "[3/4] Re-enable remote service..." -ForegroundColor Cyan
Set-Service MuMuPlayerRemoteService -StartupType Automatic -ErrorAction SilentlyContinue
Start-Service MuMuPlayerRemoteService -ErrorAction SilentlyContinue
Write-Host "      $((Get-Service MuMuPlayerRemoteService).StartType)." -ForegroundColor Green

Write-Host "[4/4] Restore login auto-start..." -ForegroundColor Cyan
if (Test-Path "$Here\backup\runkey_value.txt") {
    $v = (Get-Content "$Here\backup\runkey_value.txt" -Raw).Trim()
    Set-ItemProperty 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' -Name MuMuPlayerGlobal -Value $v
    Write-Host "      restored verbatim." -ForegroundColor Green
} else { Write-Host "      no backup value; skipped." -ForegroundColor Yellow }

Write-Host "`nAll reverted. Press Enter to close." -ForegroundColor Green
Read-Host
