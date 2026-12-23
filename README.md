<div align="center">

# ColorOS 17 Mods for Galaxy S21+ 5G (Exynos 2100)

**Reversible, KernelSU-based camera, audio, thermal, and system fixes for a ColorOS 17.0.1 port on SM-G996B.**

![Device](https://img.shields.io/badge/Device-SM--G996B%20%2F%20Exynos%202100-1428A0?style=flat-square&logo=samsung&logoColor=white)
![ROM](https://img.shields.io/badge/ROM-ColorOS%2017.0.1%20%2F%20Android%2017-3DDC84?style=flat-square&logo=android&logoColor=white)
![Root](https://img.shields.io/badge/Root-KernelSU%20Next-00C853?style=flat-square&logo=android&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-blue?style=flat-square&logo=opensourceinitiative&logoColor=white)
![Status](https://img.shields.io/badge/Audit-ALL__PERMANENT__VERIFIED-success?style=flat-square)

</div>

---

## Overview

This repository documents and packages a set of low-level fixes built while running a **ColorOS 17.0.1 (Android 17, OnePlus 13 port)** ROM on the **Samsung Galaxy S21+ 5G (`SM-G996B` / `t2s`, Exynos 2100)** rooted with **KernelSU Next**.

Every fix is **non-destructive**: instead of editing `/vendor`, `/odm`, `/system`, or `/product`, KernelSU boot scripts bind-mount patched files or configurations over the stock ones. Disabling the module and rebooting restores the original system. All five audited production modules passed a full reboot audit with expected mount counts, intact service PIDs, and matching inodes in process memory maps. The Screen Recorder Fix v1.0 is live-verified and pending post-reboot verification; Debloat CN is script-only and reversible.

> **What is and isn't in this repo:** scripts, patchers, configuration templates, app source, and technical write-ups live here. **No OEM `.apk`, `.so`, `.ko`, firmware images, or proprietary config blobs are redistributed.** You must generate patch payloads from your own legally obtained device files.

---

## Engineering Matrix

| Component | Version | Status | What it does | Verified result |
|---|---|---|---|---|
| [`coloros_camera_audio_fix`](modules/camera-audio-fix/) | **v1.1** | **Verified** (reboot PASS) | Thumb-16 patch (`00 20 70 47` = `movs r0,#0; bx lr`) on `audio.primary.exynos2100.so` at `get_rec_format` (`0x27998`) & `get_rec_multi_mic` (`0x279ec`), plus patched `liboplusmediaplayerservice.so` and `OplusCamera_patched.apk` bind-mounts. | Fixes camcorder 24-bit 4-channel distortion → **AAC 48 kHz stereo 256 kbps**, `PCM_Format(0) Channel(2)`, **0% clipping**. `AUDIO=3` mounts. |
| [`coloros_camera_60fps_fix`](modules/camera-60fps-fix/) | **v1.1** | **Verified** (reboot PASS) | Unlocks **4K60 & 1080p60** on 1× (`rear_main`) and 0.5× (`rear_wide` / IMX563) via patched `libexynoscamera3.so` (HAL frame-rate branch fix) plus Python protobuf/config patchers for `camera_unit_feature_config.protobuf` and `camera_unit_config`. | 60 fps option appears under 4K in OplusCamera UI; recording pipeline requests `3840x2160@60`. `MOD60=5` mounts. |
| [`coloros_usb_audio_fix`](modules/usb-audio-fix/) | **v1.0** | **Ready for DAC test** (reboot PASS) | Restores missing USB `devicePort` entries, routes, and `xi:include href="usb_audio_policy_configuration.xml"` in `audio_policy_configuration.xml`; expands USB module for 44.1/48 kHz 16/24-bit stereo. | USB ports (`USB Device Out/In`, `USB Headset Out/In`, `USB Host Out`) active in `dumpsys media.audio_policy`; `USB_M=2`. Physical Type-C DAC listening test pending. |
| [`SenterLevel`](apps/senter-level/) | **v1.7** | **Verified workaround** | Native Android QS Tile (`com.billy.torchlevel`) writing a 5-step sysfs LED current ramp (`0–200 mA`) to `/sys/class/camera/flash/rear_flash` to bypass the 1-step HAL torch lock (`torchStrengthMaxLevel=1`). | Fullscreen 1080×2400 overlay, 0% black seam transition, 0 errors/crashes/ANRs, 0% idle drain. |
| [`coloros_volume_curve_fix`](modules/volume-curve-fix/) | **v1.3** | **Verified** (reboot PASS) | Replaces steep AOSP 4-point volume curve in `default_volume_tables.xml` with a 5-point linear-feel curve, plus CS35L41 speaker `mixer_gains.xml` Digital PCM Volume `817 → 841` (`+3 dB`). | `50% = -7.5 dB`, `1% = -36 dB`; speaker amp +3 dB. `VOL_M=2` mounts (`default_volume_tables.xml` + `mixer_gains.xml`). |
| [`coloros_thermal_uclamp_fix`](modules/thermal-uclamp-fix/) | **v1.0** | **Verified** (reboot PASS) | Normalizes `sched_util_clamp_min` `1024 → 0` and `sched_util_clamp_min_rt_default` `1024 → 128` via `post-fs-data.sh` → `service.sh`; leaves `sched_util_clamp_max=1024` and all kernel thermal trip points untouched. | Cortex-X1 idle **2912 → 533 MHz**, `devfreq_mif` **1014 → 676 MHz**, SoC **−2–5 °C**, idle current improved by **+31 mA**. |
| [`coloros_screenrecord_fix`](modules/screenrecord-fix/) | **v1.0** | **Live-verified** (reboot pending) | Switches ColorOS Screen Recorder to Dynamic/VFR (`recording_settings_frame_rate=0`) and pins `debug.sf.enable_hwc_vds=false`; a watcher keeps the setting at `0`. | Avg fps 61–62 → **78–83**, scroll 95–119 fps, unique frames **≈2×**. Honest limits: App Drawer blur (`backgroundBlurRadius=180`) still yields **35.4% duplicate frames** and a **1.04 s peak stall**; post-reboot verification pending. See [`docs/SCREEN_RECORDER_RESEARCH.md`](docs/SCREEN_RECORDER_RESEARCH.md). |
| **Debloat CN** ([`debloat-cn/`](debloat-cn/)) | script-only | **Applied** (reversible) | Disables 29 additional ColorOS/Oplus/Heytap CN packages via `pm disable-user --user 0` (31 targets; `lockassistant` rejected by system, `htms_sandboxed` not installed). | Disabled packages **30 → 59**; rollback with `pm enable --user 0` (`rollback_debloat.sh` for the 29 CN packages, `rollback_all_disabled.sh` for all 59). |
| **Research Findings** | — | **Documented HAL limits** | **Telephoto 4A:** `S5KGW2` 64MP sensor & driver exist, but CameraService enumeration and SDK/config lack `rear_tele` mapping. **EIS/VDIS 4B:** protocol mismatch — OplusCamera sends AOSP `CONTROL_VIDEO_STABILIZATION_MODE`, Exynos HAL expects Samsung vendor tags `SWVDIS_MODE` / `SUPER_VDIS_MODE`. | See [`docs/FIELD_BUGS_RESEARCH.md`](docs/FIELD_BUGS_RESEARCH.md). |

**Deep dives:** [Audio HAL Patching](docs/AUDIO_HAL_PATCHING.md) · [Camera 60fps & Protobuf](docs/CAMERA_60FPS_PROTOBUF.md) · [Field Bugs Research (Bugs 1–5)](docs/FIELD_BUGS_RESEARCH.md) · [Screen Recorder Research](docs/SCREEN_RECORDER_RESEARCH.md)

---

## Final Documentation & Archive Manifest

All research notes and final project documentation are published (sanitized: no ADB serial, no local machine paths, no private project references):

- **[Research & Final Documentation Index](docs/RESEARCH_INDEX.md)** — entry point for all documents.
- **[Final Technical Handover](docs/HANDOVER_FINAL.md)** — complete state of every module, checksums, reboot verification checklist, Bug 1–5 findings, Debloat CN, Screen Recorder Fix, restore guide, and final archive details (20 Dec 2026 audit + 22 Dec 2026 update).
- **[Final Status Report](docs/STATUS_FINAL.md)** — closure table, corrections of stale claims, honest limitations.
- **[Historical Handover (pre-fix)](docs/HISTORY_HANDOVER_2026-12-20_PRE_FIX.md)** — provenance snapshot.
- **[Original Bug Research Notes](docs/research/)** — 8 sanitized lab documents: USB audio, flash brightness, volume curve, telephoto EIS, thermal 4K60, camera 4K60, and Screen Recorder investigation.
- **[Backup Manifest & Restore Guide](backup-manifest/README.md)** — contents of the final local archive, `SHA256SUMS.txt`, tar/sdcard manifests, the 59 disabled packages, and step-by-step restore procedure.

> **Raw backup archive:** the full 233 MiB archive (OEM `.apk`/`.so` included) is hosted in [**Release `final-archive-2026-12-23`**](https://github.com/billytandi/s21plus-coloros17-mods/releases/tag/final-archive-2026-12-23) — `kernelsu_modules_final.tar.gz` (244,055,331 bytes), `sdcard_backup_final.tar.gz` (5,593,796 bytes), `SHA256SUMS.txt`, and `disabled_packages_final.txt`. It is distributed as Release assets instead of a git commit because GitHub rejects git files over 100 MiB. Verify hashes and follow the restore steps in [`backup-manifest/README.md`](backup-manifest/README.md).

---

## Reversible Architecture

No partition is ever written permanently. KernelSU runs module scripts at boot, and patched files are bind-mounted into the **global mount namespace** (`su -mm`) so system services such as `cameraserver`, `audioserver`, `surfaceflinger`, and `vendor.samsung.hardware.camera.provider@4.0-service_64` see them.

```mermaid
flowchart TD
    A["Device boot / KernelSU Next"] --> B["KernelSU module stage<br/><code>post-fs-data.sh</code> (and <code>service.sh</code> for sysctl)"]
    B --> C["Global mount namespace (<code>su -mm</code>)"]
    C --> D["Bind-mount patched payload over stock path"]
    C --> E["Run sysctl / service normalization"]

    D --> F["/vendor/lib/hw/audio.primary.exynos2100.so"]
    D --> G["/system_ext/lib/liboplusmediaplayerservice.so"]
    D --> H["/my_product/app/OplusCamera/OplusCamera.apk"]
    D --> I["/vendor/lib64/libexynoscamera3.so"]
    D --> J["/odm/etc & /product/.../camera_unit_config<br/>camera_unit_feature_config.protobuf"]
    D --> K["/vendor/etc/audio_policy_configuration.xml<br/>usb_audio_policy_configuration.xml"]
    D --> L["/vendor/etc/default_volume_tables.xml<br/>mixer_gains.xml"]
    E --> M["/proc/sys/kernel/sched_util_clamp_min<br/>sched_util_clamp_min_rt_default"]

    F --> N["Restart audioserver / audio HAL"]
    G --> N
    H --> O["Late applier waits for sys.boot_completed=1"]
    I --> P["Restart camera provider & cameraserver"]
    J --> P
    K --> N
    L --> N

    O --> Q["Runtime effect until reboot"]
    N --> Q
    P --> Q
    M --> Q

    Q --> R["Rollback: unmount + touch <code>disable</code> (or <code>--remove</code>)<br/>then reboot / restart service"]
    R --> S["Stock /vendor, /odm, /system, /product untouched"]
```

**Boot notes**
- `coloros_camera_audio_fix` is triggered by `/odm/etc/init/zz_camera_audio_fix.rc` → `/data/adb/coloros_camera_audio_fix/boot_apply.sh`, which calls `ksud post-fs-data` once `sys.boot_completed=1`. It spawns `apply_late.sh` for the APK mount after PackageManager has scanned apps.
- `coloros_thermal_uclamp_fix` ships its own `post-fs-data.sh` that launches `service.sh` non-blocking with a PID lock at `/data/local/tmp/.uclamp_fix_running` and respects a module `disable` file.
- Always run live tests and rollback scripts with `su -mm`, not `su -c`; `su -c` mounts are invisible to system services.

---

## Repository Structure

```text
s21plus-coloros17-mods/
├── README.md
├── LICENSE
├── .gitignore
├── apps/
│   └── senter-level/                 # SenterLevel v1.7 QS torch tile (source, no APK/keystore)
│       ├── AndroidManifest.xml
│       ├── build.ps1
│       ├── README.md
│       ├── res/
│       └── src/com/billy/torchlevel/
├── backup-manifest/                  # manifests & checksums; raw assets in Release final-archive-2026-12-23
│   ├── README.md
│   ├── SHA256SUMS.txt
│   ├── release-assets.sha256.txt
│   ├── disabled_packages_final.txt
│   ├── kernelsu_modules_final.manifest.txt
│   └── sdcard_backup.manifest.txt
├── debloat-cn/                       # script-only CN debloat (30 -> 59 disabled)
│   ├── README.md
│   ├── targets.txt
│   ├── debloat.sh
│   ├── disabled_before.txt
│   ├── disabled_after.txt
│   ├── rollback_debloat.sh
│   └── rollback_all_disabled.sh
├── docs/
│   ├── AUDIO_HAL_PATCHING.md
│   ├── CAMERA_60FPS_PROTOBUF.md
│   ├── FIELD_BUGS_RESEARCH.md
│   ├── HANDOVER_FINAL.md             # final technical handover
│   ├── HISTORY_HANDOVER_2026-12-20_PRE_FIX.md
│   ├── RESEARCH_INDEX.md             # index of final & research docs
│   ├── STATUS_FINAL.md               # final status report
│   ├── SCREEN_RECORDER_RESEARCH.md
│   └── research/                     # sanitized original bug research notes (8 docs)
│       ├── BUG1_USB_AUDIO.md
│       ├── BUG2_FLASH_BRIGHTNESS.md
│       ├── BUG2_FLASH_BRIGHTNESS_BLUEPRINT.md
│       ├── BUG3_VOLUME_CURVE.md
│       ├── BUG4_TELEPHOTO_EIS.md
│       ├── BUG5_THERMAL_4K60.md
│       ├── CAMERA_4K60.md
│       └── SCREEN_RECORDER_INVESTIGATION.md
├── modules/
│   ├── camera-audio-fix/             # coloros_camera_audio_fix v1.1
│   │   ├── module.prop
│   │   ├── post-fs-data.sh
│   │   └── apply_late.sh
│   ├── camera-60fps-fix/             # coloros_camera_60fps_fix v1.1
│   │   ├── module.prop
│   │   ├── post-fs-data.sh
│   │   ├── install_60fps_mod.sh
│   │   ├── fix_60fps_mod.sh
│   │   └── rollback_camera_60fps_fix.sh
│   ├── usb-audio-fix/                # coloros_usb_audio_fix v1.0
│   │   ├── module.prop
│   │   ├── post-fs-data.sh
│   │   ├── install_bug1_module.sh
│   │   └── rollback_usb_audio_fix.sh
│   ├── volume-curve-fix/             # coloros_volume_curve_fix v1.3
│   │   ├── module.prop
│   │   ├── post-fs-data.sh
│   │   └── rollback_volume_curve_fix.sh
│   ├── thermal-uclamp-fix/           # coloros_thermal_uclamp_fix v1.0
│   │   ├── module.prop
│   │   ├── post-fs-data.sh
│   │   ├── service.sh
│   │   └── rollback_thermal_uclamp_fix.sh
│   └── screenrecord-fix/             # coloros_screenrecord_fix v1.0 (no mounts)
│       ├── module.prop
│       ├── system.prop
│       ├── post-fs-data.sh
│       ├── service.sh
│       ├── watcher.sh
│       └── rollback_screenrecord_fix.sh
└── tools/
    ├── camera-protobuf-patcher/
    │   ├── patch_60fps_cfg.py
    │   ├── pb_patch.py
    │   ├── pbscan.py
    │   ├── patch_4k60.py
    │   └── apply_cfg60.sh
    ├── volume-curve-analyzer/
    │   └── analyze_curves.py
    └── verify_reboot.sh
```

---

## Quick Verification (`verify_reboot.sh`)

Copy `tools/verify_reboot.sh` to the device (for example `/data/local/tmp/verify_reboot.sh`) and run it inside the global mount namespace after a fresh reboot:

```bash
adb -s <DEVICE_SERIAL> push tools/verify_reboot.sh /data/local/tmp/verify_reboot.sh
adb -s <DEVICE_SERIAL> shell "su -mm -c 'sh /data/local/tmp/verify_reboot.sh'; rm -f /data/local/tmp/verify_reboot.sh"
```

Expected baseline after reboot:

| Check | Expected |
|---|---|
| Mount counts | `MOD60=5`, `AUDIO=3`, `USB_M=2`, `VOL_M=2` |
| XML targets | `/vendor/etc/audio_policy_configuration.xml` = 1, `usb_audio_policy_configuration.xml` = 1, `default_volume_tables.xml` = 1, `mixer_gains.xml` = 1 |
| Service PIDs | `audioserver`, `android.hardware.audio.service`, camera provider, `system_server`, `surfaceflinger` stable across the 2 checks |
| Camera map | camera provider maps `libexynoscamera3.so` from the module inode |
| Audio map | audio HAL maps `audio.primary.exynos2100.so` with matching module/system inode |
| USB policy | `USB Device Out`, `USB Headset Out`, and `USB Host Out` present |
| Volume curve | `STREAM_MUSIC` speaker shows `(1,-3600), (15,-2000), (30,-1300), (50,-750), (100,0)` |
| uclamp | `sched_util_clamp_min=0`, `rt=128`, `max=1024` |
| Screen Recorder Fix | `getprop debug.sf.enable_hwc_vds` = `false`; `settings get system recording_settings_frame_rate` = `0` (post-reboot verification pending) |

For manual checks, use `grep -c <module_id> /proc/self/mountinfo` counts and `logcat`/`dumpsys media.audio_policy`/`dumpsys media.camera` for runtime behavior.

---

## Rollback Instructions

Each module can be disabled without deleting it, or removed completely with `--remove`.

```bash
# Disable a module and unmount its payloads (example: camera 60fps module)
adb -s <DEVICE_SERIAL> shell "su -mm -c 'sh /data/adb/modules/coloros_camera_60fps_fix/rollback_camera_60fps_fix.sh'"

# Or manually: disable module, unmount, restart affected service, reboot to be certain
adb -s <DEVICE_SERIAL> shell "su -c 'touch /data/adb/modules/coloros_camera_60fps_fix/disable'"
adb -s <DEVICE_SERIAL> reboot
```

| Module | Rollback script | Notes |
|---|---|---|
| `coloros_camera_audio_fix` | Disable module and reboot; for live unmount, unmount the three bind targets in a `su -mm` shell | Also triggered through `boot_apply.sh`; disabling module prevents boot apply |
| `coloros_camera_60fps_fix` | `rollback_camera_60fps_fix.sh [--remove]` | Unmounts 5 payloads, disables/removes module, restarts camera provider, force-stops camera |
| `coloros_usb_audio_fix` | `rollback_usb_audio_fix.sh [--remove]` | Unmounts 2 XMLs, disables module, restarts audioserver |
| `coloros_volume_curve_fix` | `rollback_volume_curve_fix.sh [--remove]` | Unmounts volume tables and mixer gains, restarts audioserver/audio HAL |
| `coloros_thermal_uclamp_fix` | `rollback_thermal_uclamp_fix.sh [--remove]` | Restores `1024` / `1024` sysctls, disables/removes module |
| `coloros_screenrecord_fix` | `rollback_screenrecord_fix.sh [--remove]` | Stops watcher, restores `recording_settings_frame_rate=60`, writes `disable` or removes module |
| Debloat CN | `debloat-cn/rollback_debloat.sh` (29 CN packages) or `rollback_all_disabled.sh` (all 59) | Runs `pm enable --user 0 <pkg>`; verify with `pm list packages -d` |
| `SenterLevel` | `adb uninstall com.billy.torchlevel` + write `0` to `/sys/class/camera/flash/rear_flash` | No KernelSU module needed |

**Anti mount-stack:** module scripts unmount an existing mount for the same target before binding again. After rollback, confirm each target path has `0` or `1` mount in `/proc/self/mountinfo`.

---

## Legal / Proprietary Notice

- This project is **independent research** for interoperability and personal device customization. It is not affiliated with, endorsed by, or sponsored by Samsung Electronics, OPPO/ColorOS, OnePlus, Google, or the KernelSU project.
- **No proprietary OEM binaries are bundled or redistributed** — including but not limited to `OplusCamera.apk`, `audio.primary.exynos2100.so`, `liboplusmediaplayerservice.so`, `libexynoscamera3.so`, camera configs, audio policy XMLs, and firmware images.
- Scripts in this repository expect you to supply files extracted from **your own device**. Binaries and local dumps are excluded via `.gitignore`.
- Flashing, rooting, bind-mounting vendor libraries, or modifying system behavior can void warranties and may cause data loss or device instability. **Use at your own risk.**
- Project code and documentation are licensed under the [MIT License](LICENSE). Third-party trademarks and firmware remain the property of their respective owners.
