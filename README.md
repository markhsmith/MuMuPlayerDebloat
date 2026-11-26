# MuMuPlayer Debloat

PowerShell scripts to remove ads, telemetry, crash reporting and background bloat from
MuMuPlayer (global), keeping account login, store API and updates working.

Tested on MuMuPlayer 6.8.9.0 with an Android 15 instance on Windows 11.

## Usage

Make sure that you have installed MuMu Player and an Android instance is running.

Right-click the `apply-all.ps1` script and choose Run with PowerShell. You can also run it from a PowerShell window:

```powershell
powershell -ExecutionPolicy Bypass -File .\apply-all.ps1
```
Then right-click the `android-ads-disable.ps1` script and choose Run with PowerShell, or from a PowerShell window:

```powershell
powershell -ExecutionPolicy Bypass -File .\android-ads-disable.ps1
```
The Android script will wait for about 20 seconds before exiting. During this time, **do not restart the emulator or close the instance**. This is to prevent the changes not applying. After the script exits, you can safely restart the emulator.

| Script | Description |
|---|---|
| `apply-all.ps1` | Applies every Windows-side change. |
| `revert-all.ps1` | Undoes the Windows-side changes and restores the original settings. |
| `android-ads-disable.ps1` | Applies the Android-side changes to every running instance. An instance must be running. Re-run if you create new instances. |
| `android-ads-enable.ps1` | Reverts the Android-side changes. |

## `apply-all.ps1`

1. Routes Sentry, FCount/Sensors analytics and the ad image CDN in
   `C:\Windows\System32\drivers\etc\hosts` to null. These entries will be in a marked block. A backup is saved at `hosts.mumu-bak`.
2. Clears `%APPDATA%\Netease\MuMuPlayerGlobal\data\startupImage` and makes it read-only to disable the splash ad and prevent it from coming back.
3. Stops and disables `MuMuPlayerRemoteService` (and kill RemoteBackend/RemoteHealthd). These handle cloud phone and phone remote control.
4. Removes the `HKCU\...\Run\MuMuPlayerGlobal` entry that starts MuMu at Windows login.

On the first run, the original splash-ad cache and the autostart command are saved to `.\backup\` so that they can be reverted by `revert-all.ps1`. You can run that to revert the above changes.

## `android-ads-disable.ps1`

- Disables the "Ad" banner and "Games for you" home-screen widgets and the ad-tracking receiver.
- Disables the OAID advertising-ID provider (`com.nemu.oaidmanager`).
- Disables the game accelerator (`com.mumu.acc`) and the app cloner (`com.netease.mumu.cloner`).
- Disables and hides the MuMu store (`com.mumu.store`). This stops the full-screen launcher popup ad and removes the launcher's "Search games" bar, which only appears when the store is installed.

All of these are `pm disable` / `pm hide` changes. You can run `android-ads-enable.ps1` if you want to see the launcher ads or MuMu store again.

## Disclaimer

Not affiliated with NetEase.
