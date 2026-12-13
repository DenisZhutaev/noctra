<p align="center"><img src="Packaging/Bat.png" width="116" alt="Noctra"></p>
<h1 align="center">Noctra</h1>
<p align="center">Keep your MacBook awake with the lid closed.</p>
<p align="center"><a href="https://github.com/DenisZhutaev/noctra/releases/tag/v0.6.0">Download 0.6.0</a> · <a href="README.md">Русский</a> · macOS 14+ · Apple silicon and Intel</p>

Give a build, download or test run time to finish. Choose a duration in the menu bar, wait for the screen to lock and listen for the tone. Unlocking the screen ends the session.

<p align="center">
  <img src="docs/ready.png" width="45%" alt="Timer controls">
  &nbsp;
  <img src="docs/active.png" width="45%" alt="Active session">
</p>

## Get started

1. Download **Noctra-0.6.0.zip** from [Releases](https://github.com/DenisZhutaev/noctra/releases), extract it and move Noctra to Applications. This preview uses an ad hoc signature and is not notarized. macOS may block it. You can build from source below.
2. Connect power and enable the NoctraGuard service in Noctra. If prompted, allow background activity under System Settings → General → Login Items & Extensions. Choose English under Settings → Language.
3. Click the bat, choose a timer and start. You have three seconds to cancel automatic locking. **Only close the lid after the tone.** If the tone never sounds, keep the lid open and check the Service tab.
4. Unlock to stop. Open the log for session duration, battery change and peak CPU temperature when available.

Choose **∞** for no timer, set an end time, follow a process or schedule a daily session. Battery use is opt-in. The battery cutoff and thermal checks still apply with no timer.

## Before leaving your Mac

Keep it on a hard, ventilated surface and out of bags. Test a short session on your hardware first. The interface and service handshake were tested. Physical lid closure and fault recovery with real sleep settings remain unverified.

NoctraGuard temporarily changes the system sleep setting. If the app stops checking in, the service attempts to restore sleep. End the session and disconnect the service before uninstalling. Settings and reports are stored locally. Review exported logs before sharing them.

## Build from source

Use Xcode with Swift 5.10 or later on macOS 14+.

```sh
git clone https://github.com/DenisZhutaev/noctra.git
cd noctra
swift test
sh package.sh
```

Install the app from the resulting universal ZIP to test the bundled service.
