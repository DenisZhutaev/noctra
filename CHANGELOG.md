# Changelog

## [0.7.0](https://github.com/DenisZhutaev/noctra/releases/tag/v0.7.0) · Build 16 · December 14, 2026

- Added six system health checks under **Settings → Service**, with a manual recheck and a repair option for an unresponsive service.
- Added a connection retry before screen lock and separate guidance when sleep is already disabled.
- Added checks for Amphetamine and KeepingYouAwake alongside the existing ClamDown check.
- NoctraGuard now checks battery and thermal limits on every renewal. A separate watchdog monitors the service queue.
- Added repeated sleep checks after interruptions and rejected late replies from failed connections.
- Replaced raw event export with a local diagnostic summary. Event history stays on the Mac and retains up to 100 entries.

## 0.6.0 · Build 15 · December 13, 2026

First public preview for macOS 14 and later.

- Light and dark menu bar views with guidance on when to close the lid.
- Timed sessions, unlimited sessions, daily schedules, and sessions tied to a process.
- A three-second countdown before automatic screen locking and optional right-click start.
- A separate NoctraGuard service that confirms readiness before the screen locks.
- Thermal monitoring, a configurable battery cutoff, and session reports.

[Setup and limitations](README.md) · [Service and local data](SECURITY.md)
