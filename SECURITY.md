# Sleep service and local data

## Why Noctra requests administrator approval

NoctraGuard runs as a system service. Once the screen locks, it uses `pmset` to temporarily change the system-wide sleep setting. Avoid running multiple sleep control apps at the same time.

Before automatically locking the screen, Noctra checks that the service responds. The NoctraGuard client and service check each other’s code signatures over XPC. Version 0.6.0 uses an ad hoc signature. macOS may ask you to approve the service again after an update.

## If Noctra stops responding

The service tries to restore sleep if the connection drops or the app misses five seconds of check-ins. On startup, the service also checks for an unfinished session. Recovery tests use a simulated sleep switch.

Keep the lid open. Restart Noctra and check **Settings → Service**. To inspect the current setting without changing it, run this command in Terminal.

```sh
pmset -g | grep SleepDisabled
```

A value of `0` means this setting allows sleep. If it stays at `1` after the session ends, check for other power management apps and follow the recovery instructions in Noctra.

## Local data

Settings, the event log, and the last 50 reports stay on your Mac. When you select a process, Noctra lists process names for the current user and reads command-line arguments for selected programs to identify supported tasks. Arguments may contain sensitive information.

Review logs and screenshots before sharing them. Remove usernames, paths, credentials, and private project details. Keep secrets and vulnerability exploitation instructions out of public issues.

## Uninstall

1. Unlock the screen and wait for the session to end. Clear the history first if you want to remove the reports.
2. Open **Settings → Service** and disconnect the service.
3. Quit Noctra and remove it from Applications.
