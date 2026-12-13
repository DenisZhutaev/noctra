<p align="center"><img src="Packaging/Bat.png" width="116" alt="Noctra"></p>
<h1 align="center">Noctra</h1>
<p align="center"><strong>Keep your MacBook awake with the lid closed</strong></p>
<p align="center">
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-252338?style=flat-square&logo=apple">
  <img alt="Apple Silicon and Intel" src="https://img.shields.io/badge/Universal-Apple%20Silicon%20%2B%20Intel-6B49CC?style=flat-square">
  <img alt="SwiftUI" src="https://img.shields.io/badge/SwiftUI-native-5282C9?style=flat-square&logo=swift&logoColor=white">
</p>
<p align="center"><a href="https://github.com/DenisZhutaev/noctra/releases/tag/v0.7.0"><strong>Download 0.7.0</strong></a> · <a href="README.ru.md">Русский</a> · <a href="SECURITY.md">Security</a> · <a href="https://github.com/DenisZhutaev/noctra/issues">Feedback</a></p>

Let a build, download, or test run finish while your MacBook stays on your desk. Choose a duration from the menu bar, wait for the screen to lock, and close the lid after the tone. Unlocking the screen ends the session.

<p align="center">
  <img src="docs/ready-en.png" width="45%" alt="Choose a one-hour session in light mode">
  &nbsp;
  <img src="docs/active-en.png" width="45%" alt="Elapsed time for a session without a timer in dark mode">
</p>

## What's new in 0.7.0

Open **Settings → Service** to see whether Noctra can manage sleep. **System health** checks the service, connection, sleep setting, thermal state, power source and known conflicts.

<p align="center"><img src="docs/health-en.png" width="460" alt="System health with six checks and a local diagnostics export"></p>

- If the service fails to respond before screen lock, Noctra retries once. If sleep is already disabled, it asks you to check for another session.
- NoctraGuard checks battery and thermal limits on every renewal, even without a timer.
- **Export diagnostics** saves a local status report without names, paths, process IDs or raw log messages.

**Upgrading from 0.6.0?** End the session, quit Noctra and replace the app in Applications. Open **Settings → Service → Check again**. Choose **Repair** if the service still fails to respond, or **Connect** if disconnected. macOS may ask for approval again.

## Get started

1. Download **[Noctra-0.7.0.zip](https://github.com/DenisZhutaev/noctra/releases/download/v0.7.0/Noctra-0.7.0.zip)**, unzip it, and move Noctra to Applications.
2. Connect your power adapter and open Noctra. To switch to English, open **Настройки → Язык / Language → English**.
3. Click **Connect service**. If prompted, go to **System Settings → General → Login Items & Extensions** and allow Noctra to run in the background.
4. Click the bat in the menu bar. Choose **1 h** and click **Start for 1 hour**. You have three seconds to cancel before the screen locks.
5. **Wait for the tone before closing the lid.** If you hear nothing, leave the lid open, check the power adapter, and test the connection under **Settings → Service**.

> [!IMPORTANT]
> This preview uses an ad hoc signature. It has no Developer ID signature or Apple notarization, so macOS may block it. You can [build from source](#build-from-source). Keep macOS security protections enabled.

## Choose a session

| What you want to do | What to select |
| --- | --- |
| Give a download another half hour | **30 min** in the menu |
| Keep your Mac awake until morning | **More modes** → choose an end time |
| Wait for a build to finish | **More modes** → select the process or enter its PID |
| Start a session every evening | Set a daily start and end time |
| Work until you unlock the screen | **∞** for no timer |

By default, Noctra requires external power. Under **Protection**, you can allow battery use and choose a cutoff from 10% to 50%. On battery power, the session ends when the charge reaches that threshold. Battery and thermal checks still apply with **∞** selected.

<details>
<summary><strong>Settings, sensors, and session reports</strong></summary>

<p align="center"><img src="docs/settings-en.png" width="500" alt="Noctra settings"></p>

- Enable **Right-click to start** to reuse your selected settings.
- Show CPU temperature in the menu bar or expand the sensor readings below the start button. Available sensors vary by model.
- **Energy saving** samples sensors less often when temperature alerts are off.
- Open **History** after unlocking to review session duration, battery change, and peak CPU temperature when available.

</details>

## Before you step away

Leave your MacBook on a hard, well-ventilated surface. Keep it out of bags while it is running. Try a short session on your hardware first. All 33 automated tests passed for 0.7.0. We also verified the service connection and repeated the six checks on a Mac. Operation with the physical lid closed and recovery after a crash with real sleep settings remain unverified.

[How NoctraGuard works, what stays on your Mac, and how to uninstall](SECURITY.md)

## Build from source

Use macOS 14 or later and Xcode with Swift 5.10 or later. The default build has no external package dependencies.

```sh
git clone https://github.com/DenisZhutaev/noctra.git
cd noctra
swift test
sh package.sh
```

The script builds the app and service for Apple silicon and Intel, verifies the local signature, and creates `Noctra-0.7.0.zip`. Install the app from this archive in Applications to test the bundled service.

[Changelog](CHANGELOG.md) · [Report a bug](https://github.com/DenisZhutaev/noctra/issues/new)
