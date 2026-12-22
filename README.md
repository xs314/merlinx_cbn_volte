# merlinx_cbn_volte

A KernelSU Next module for the Redmi 10X 4G / Redmi Note 9 (merlinx) that keeps China Broadnet (CBN, 46015) IMS/VoLTE registered on Android 13 (ArrowOS Extended 13, kt4.19, S-Vendor).

## Background

Log analysis showed that when the system's connectivity validation fails, Android triggers data-stall recovery and resets the modem. MediaTek then reloads the operator configuration, which disables VoLTE for the CBN SIM: mobile data still works, but voice calls and SMS stop working.

This module watches the IMS state and requests VoLTE again when it goes down.

## Requirements

- Device: merlinx (Redmi 10X 4G / Redmi Note 9)
- Android 13 (SDK 33), ArrowOS Extended 13 (kt4.19, S-Vendor)
- Baseband `MOLY.LR12A.R3.MP.V98.1.P24`
- KernelSU Next with `/data/adb/ksu/bin/resetprop` and `/data/adb/ksu/bin/busybox`

## Installation

1. In the KernelSU Next manager, install `merlinx_cbn_volte-v1.3.0.zip` from local storage (or use the zip on the Releases page).
2. Reboot.

The module starts automatically after boot.

## Usage

No configuration is required. The module's Action button shows recent events, starts the watchdog if it is not running, and runs a registration check.

Logs are written to `/data/adb/modules/merlinx_cbn_volte/watch.log` (rotated at 16 KiB) and `last.log`.

## How it works

- The watchdog listens to logcat for relevant events: NetworkMonitor validation probes, data-stall recovery events (`DSRM-*`: `doRecovery()`, `modem reset`, `restarting radio`), RIL/rild events and `mtkfusionrild`.
- If no event occurs, it re-checks every 120 seconds. (v1.2 used a 30-second polling loop; v1.3 is event-driven.)
- On each wake-up it also checks whether the `mtkfusionrild` PID has changed and whether `persist.vendor.mtk.volte.enable` is 0 or 2.
- The check runs `app_process` and calls `ITelephony.isImsRegistered` / `isAvailable`. IMS is considered lost only when IMS, voice and SMS are all unavailable.
- Recovery: temporarily set `persist.vendor.mtk_dynamic_ims_switch` to 0 in memory, call MTK `IMtkImsService.setFeatureValue` for subscription 1 to request VoLTE, then restore the property to 1.
- Cooldowns: 5 minutes after a success, 15 minutes after a failure, 30 minutes after a second failure. If data is observed disconnected repeatedly, automatic recovery is paused until the next boot.

SIM 1 must be the CBN SIM (46015). If a second SIM is active, its mobile data and data roaming must be disabled. The module skips its work during calls, airplane mode, SIM changes, or no service.

## Files

| File | Description |
|---|---|
| `module.prop` | Module metadata |
| `customize.sh` | Install-time checks: device, Android version, baseband, KernelSU tools |
| `service.sh` | Starts `watch.sh` at boot |
| `watch.sh` | Main loop: waits for logcat events or a 120-second timeout |
| `run.sh` | Check, recovery, cooldown and safety logic |
| `common.sh` | Shared helpers |
| `action.sh` | Action button entry |
| `src/Cbn.java`, `classes.dex` | Telephony / MTK IMS calls via `app_process` |
| `skip_mount` | No mount |

## Build

Compile `src/Cbn.java` with `javac --release 8`, then convert it to `classes.dex` with Android D8 (`--min-api 30`). The rest is shell scripts; pack all files into a zip with the same layout as the module zip.

## Notes

- Does not replace the kernel, manager or baseband; does not modify APN, preferred network mode, default SIM, or roaming settings.
- `persist.vendor.mtk_dynamic_ims_switch` is only changed in memory and restored immediately; the persistent value is untouched.
- Does not reset the modem, toggle airplane mode or reboot the device.
- Cannot fix problems caused by poor signal, carrier restrictions or baseband faults.

## Changelog

- v1.3.0 — Event-driven watchdog (logcat events + 120 s fallback); README rewritten.
- v1.2.0 — Watchdog added (automatic recovery, cooldowns, dual-SIM protection).
- v1.1.0 / v1.0.0 — Manual recovery script.

## License

[MIT](LICENSE)