# Endpoint Health Baseline

[![tests](https://github.com/afnan079/endpoint-health-baseline/actions/workflows/tests.yml/badge.svg)](https://github.com/afnan079/endpoint-health-baseline/actions)

Checks a Windows 11 device against a written baseline and says what to do about each failure. It is read-only.

```powershell
./Test-Endpoint.ps1                                          # this device, run elevated
./Test-Endpoint.ps1 -SnapshotPath ./samples/unhealthy.json   # sample data, any OS
```

```text
Endpoint: LAB-WIN11-02
[Unknown] BitLocker on system drive (actual: , expected: eq True)
          -> Confirm TPM is ready and the recovery key is escrowed, then enable BitLocker.
[Fail   ] Defender signature age (days) (actual: 11, expected: le 3)
          -> Run Update-MpSignature. If it fails, check proxy and DNS.
```

## What it checks

| Check | Baseline | Severity |
| --- | --- | --- |
| BitLocker on system drive | On | High |
| Defender real-time protection | On | High |
| Defender signature age | 3 days or less | High |
| Firewall | On for all profiles | High |
| Last update | 45 days or less | High |
| Free disk space | 15% or more | Low |
| Uptime | 14 days or less | Low |
| Local administrators | 2 or fewer | Low |

Change the thresholds in `config/baseline.json`. No code edits are needed.

## Design decisions

- **Unknown is never a pass.** If BitLocker cannot be read, the result says so.
- **Exit code 1 means remediation is needed**, the convention Intune uses for detection scripts. Low severity failures are shown but do not trigger it.
- **Collecting and judging are separate functions**, so the rules can be tested without a Windows machine.

## Tests

6 Pester 4.10.1 tests, run with `Invoke-Pester ./tests`. They cover the rules, not the Windows data collection.

## Limits

To use this in Intune, combine the module, baseline and script into one file. `Get-HotFix` does not list every update type, so treat the update age as a prompt to look closer.
