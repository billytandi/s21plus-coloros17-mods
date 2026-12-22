# Field Bugs Research — Root Causes, Metrics, and HAL Limits

This document summarizes the five field issues investigated on the **Galaxy S21+ 5G (`SM-G996B` / Exynos 2100)** running **ColorOS 17.0.1 (Android 17)** with **KernelSU Next**. Status values reflect the full reboot audit (`ALL_PERMANENT_VERIFIED`).

| Bug | Area | Status | Key result |
|---|---|---|---|
| 1 | Type-C AUX adapter (Vention USB-C to 3.5 mm **with DAC**) | `PERMANENT_MODULE_READY_PENDING_USER_DAC_TEST` | USB policy ports restored and active; physical DAC plug test pending |
| 2 | QS / notification-bar flashlight brightness | `PARTIAL_WORKAROUND` | 5-step `SenterLevel` QS tile (60–200 mA) bypasses 1-step HAL lock |
| 3 | Non-linear media volume curve | `FIXED_VERIFIED` (reboot PASS) | 5-point curve + CS35L41 +3 dB speaker gain |
| 4 | 4A telephoto (`S5KGW2`) & 4B EIS/VDIS/OIS | `SKIPPED_BY_USER` | HAL enumeration / protocol limits documented |
| 5 | Thermal throttling / 4K60 framedrops + idle drain | `FIXED_VERIFIED` (reboot PASS) | `uclamp_min` normalized; X1 idle 2912 → 533 MHz |

---

## Bug 1 — Type-C AUX Audio (USB DAC)

**Module:** `coloros_usb_audio_fix` v1.0 (`USB_M=2` mounts, reboot PASS)  
**Hardware:** Vention Type-C to 3.5 mm adapter **with DAC** (digital USB audio, not passive analog).

### Root cause

The ported ROM's `/vendor/etc/audio_policy_configuration.xml` was missing all USB audio declarations: no USB `devicePort` entries, no USB routes, and no `<xi:include href="usb_audio_policy_configuration.xml"/>`. At boot, AudioPolicyManager logged:

```text
W APM::HwModule: could not find HW module for device (AUDIO_DEVICE_OUT_USB_HEADSET,04000000)
```

The underlying stack was complete and ready: kernel modules (`snd_usb_audio`, `usb_typec_manager`, `pdic_max77705`, `dwc3`, `exynos_usb_audio_offloading`) and `audio.primary.exynos2100.so` / `audio.usb.default.so` all support USB audio.

### Fix

1. `audio_policy_configuration.xml`:
   - Added `devicePort` entries in `<module name="primary">`: `USB Device Out` (`AUDIO_DEVICE_OUT_USB_DEVICE`), `USB Headset Out` (`AUDIO_DEVICE_OUT_USB_HEADSET`), `USB Device In` (`AUDIO_DEVICE_IN_USB_DEVICE`), `USB Headset In` (`AUDIO_DEVICE_IN_USB_HEADSET`).
   - Added matching routes for playback and capture.
   - Added `<xi:include href="usb_audio_policy_configuration.xml"/>`.
2. `usb_audio_policy_configuration.xml`:
   - Expanded `<module name="usb" halVersion="2.0">` with `AUDIO_FORMAT_PCM_16_BIT` and `AUDIO_FORMAT_PCM_24_BIT_PACKED` at 44100/48000 Hz stereo for `USB Host Out` (`AUDIO_DEVICE_OUT_USB_ACCESSORY`).
   - Deliberately did **not** duplicate `USB_DEVICE` / `USB_HEADSET` inside `<module name="usb">` to avoid conflicting with primary HAL routing/offload.

### Verification & open item

- `dumpsys media.audio_policy` now lists `"USB Device Out"`, `"USB Headset Out"`, `"USB Device In"`, `"USB Headset In"` and `USB Host Out`; boot log shows 0 XML parse errors and 0 `could not find HW module for device (AUDIO_DEVICE_OUT_USB_HEADSET)` errors.
- **Pending:** physical listening test with the Vention DAC. While connected to a PC for ADB, the Type-C role is locked to `ufp/device`; test without the PC cable so CCIC can switch to `host/dfp`. OTG is not blocked by `persist.sys.oplus.otg_support` (absent on this port) and `usb_audio_automatic_routing_disabled` is not set (auto-routing active).
- **Plan B if silent:** move `USB_DEVICE` / `USB_HEADSET` declarations from `<module name="primary">` into `<module name="usb">` so `audio.usb.default.so` handles routing directly; then re-check with the DAC connected and inspect `dumpsys usb` and `/proc/asound/cards`.

---

## Bug 2 — Flashlight Brightness in Quick Settings

**Status:** `PARTIAL_WORKAROUND` — installed and verified; zero impact on other modules.

### Root cause

Every camera device runs on `device@3.5/legacy/0..4` with:

- `strengthMaximumLevel (50002) = 1`
- `torchStrengthMaxLevel (40009) = 1`

The vendor camera libraries (`camera.exynos2100.so`, `libexynoscamera3.so`) do not implement `turnOnTorchWithStrengthLevel`, so the stock ColorOS SystemUI brightness slider is locked to one step.

### Driver mapping (live discovery)

The sysfs node `/sys/class/camera/flash/rear_flash` (`s2mpb02_store`) accepts specific validated levels:

| Written value | Driver transition | LED current |
|---|---|---|
| `0` | OFF (`flash:0, torch:0`) | 0 mA |
| `1001` | `0 -> 3` | 60 mA |
| `1002` | `1 -> 5` | 100 mA |
| `1004` | `3 -> 6` | 120 mA |
| `1006` | `5 -> 8` | 160 mA |
| `1009` | `8 -> 10` | 200 mA |

Direct values like `5`, `10`, or `15` are rejected by the driver with `Invalid value`.

### Workaround: SenterLevel v1.7

- Native QS tile app **`com.billy.torchlevel`** v1.7 (`versionCode=8`, `minSdk=30`, `targetSdk=35`), source in [`apps/senter-level/`](../apps/senter-level/).
- Five brightness steps mapped to the validated sysfs values above (0–200 mA).
- Transition polish: `ActivityOptions.makeCustomAnimation(0, 0)`, `FLAG_LAYOUT_NO_LIMITS`, `LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS`, and `blurBehindRadius=72` from frame 0 eliminate the card-slide and black cutout seam.
- Verified via repeated QS tile clicks: full 1080×2400 edge-to-edge overlay, 0 errors, 0 crashes, 0 ANRs, and 0% idle battery drain when off.
- Requires enabling the app in **KernelSU Next Manager → Superuser**.

---

## Bug 3 — Non-Linear Volume Curve

**Module:** `coloros_volume_curve_fix` v1.3 (`versionCode=4`, `VOL_M=2`, reboot PASS)

### Root cause

ColorOS 17 exposes 161 stepless media volume levels (`ro.oplus.audio.support.stepless_volume=true`, max 160), but `default_volume_tables.xml` still used the steep AOSP 4-point curve:

```text
(1, -5800) (20, -4000) (60, -1700) (100, 0)   # 1% = -58 dB, 50% = -22.75 dB
```

Small decreases from 100% dropped output sharply. AudioFlinger showed 0 active effect chains; the speaker path was not being attenuated by a DSP effect.

### Fix (v1.3)

- Bind-mount `/vendor/etc/default_volume_tables.xml` with a 5-point curve for `AUDIO_STREAM_MUSIC` across `DEVICE_CATEGORY_{HEADSET,SPEAKER,EARPIECE,EXT_MEDIA}`:

```text
(1, -3600) (15, -2000) (30, -1300) (50, -750) (100, 0)
```

- Bind-mount `/vendor/etc/mixer_gains.xml`, raising the Cirrus **CS35L41** speaker Digital PCM Volume from `817` (0.0 dB) to `841` (`+3.0 dB`; step resolution 0.125 dB) on the 12 speaker media paths.
- `audio_policy_configuration.xml` is intentionally untouched (`speaker_drc_enabled=true` stays), avoiding mount conflicts with Bug 1.

### Result

| Slider | Stock | v1.3 active |
|---|---|---|
| 100% | 0.0 dB | 0.0 dB (+3 dB at speaker amp) |
| 50% | -22.75 dB | **-7.5 dB** |
| 20% | -40.0 dB | **-17.0 dB** |
| 1% | -58.0 dB | **-36.0 dB** |

Verified in `dumpsys media.audio_policy` (`STREAM_MUSIC (id: 5)`) after reboot.

---

## Bug 4 — 4A Telephoto (`S5KGW2`) & 4B EIS/VDIS/OIS

**Status:** `SKIPPED_BY_USER` (HAL/protocol limits documented)

### 4A — Telephoto sensor enumeration

Earlier notes claimed no telephoto sensor existed on this port. That is **incorrect**:

- `REAR3_CAMINFO` is valid with OIS (`OVNK515D7150506`); the kernel reads `rear3_dualcal` calibration.
- `libexynoscamera3.so` contains `ExynosCameraSensorGW2C1/C2` and `ExynosCameraSensorGW2Base` drivers for the **S5KGW2 64 MP** sensor.
- A 1-byte patch in `camera.exynos2100.so` at file offset `0x54d9` (`0x4d → 0xe9`, raising the enumerated camera ID limit from 19 to 58) successfully exposed `device@3.5/legacy/5` as `S5KGW2` (`static info: 6 devices`).
- **Blocker:** CameraService entered an `ADD/REMOVE device 0..4` loop (`Number of camera devices: 0`) when device 5 was exposed, destabilizing all cameras. Additionally, `com.oplus.camera.unit.sdk.jar` and `camera_unit_config` (`["0","1","2","50"]`) have no `rear_tele` type mapping (props only define `rear_wide=2`, `front_wide=3`; `uw_modes`/`uw_zoom` empty).
- Binding a config with `camera_id_list=["0","1","2","4"]` opened the camera without crash, but UI showed 0 tele buttons and logcat spammed `getLogicalCameraType, cameraTypeArray is null or the length is 0`. Telephoto requires a deeper CameraService/UniHAL + SDK mapping project, so it is closed.

### 4B — EIS / VDIS / OIS protocol mismatch

- **Hardware present:** `LSM6DSO` gyro at 500 Hz; vendor libraries `libeis_*`, `libvdis_*` present; OIS functional on main camera (`ois_mode 102`).
- **Root cause:** *protocol mismatch*.
  - OplusCamera sends AOSP `ANDROID_CONTROL_VIDEO_STABILIZATION_MODE` (`0`/`1`).
  - Exynos HAL advertises `availableVideoStabilizationModes=[0]` and expects Samsung vendor tags `SWVDIS_MODE` / `SUPER_VDIS_MODE`.
  - The UniHAL VDIS table supports at most `1920x1080@30`, not 4K60.
- Enabling stabilization therefore requires a compatibility layer in the HAL/camera stack (or vendor-tag translation in the app), not a config toggle. Closed by user decision.

---

## Bug 5 — Thermal / 4K60 Framedrop and Idle Battery Drain

**Module:** `coloros_thermal_uclamp_fix` v1.0 (`post-fs-data.sh` → `service.sh`, reboot PASS)

### Root cause

Kernel `sched_util_clamp_min` and `sched_util_clamp_min_rt_default` were both **`1024`** (max) — likely the default in the Floppy `5.4.302-Floppy-v1.1.2-KN` kernel. This pinned the big Cortex-X1 cluster (`policy7`) near maximum frequency and held `devfreq_mif` high even at idle, causing heat, battery drain, and throttling/frame drops before 4K60 recording even started.

### Fix

`service.sh` waits for `sys.boot_completed=1` plus 10 s, then writes:

| Sysctl | Before | After |
|---|---|---|
| `/proc/sys/kernel/sched_util_clamp_min` | `1024` | **`0`** |
| `/proc/sys/kernel/sched_util_clamp_min_rt_default` | `1024` | **`128`** |
| `/proc/sys/kernel/sched_util_clamp_max` | `1024` | `1024` (unchanged) |

It also resets any `cpu.uclamp.min >= 90%` in `/dev/cpuctl/*/` and logs actions to `/data/local/tmp/coloros_thermal_uclamp_fix.log`.

### Measured results

| Metric | Before | After |
|---|---|---|
| `sched_util_clamp_min` / `rt_default` / `max` | `1024 / 1024 / 1024` | **`0 / 128 / 1024`** |
| `policy7` (Cortex-X1) idle frequency | `2912000 kHz` (pinned max) | **`533 kHz`** |
| `devfreq_mif` frequency | `1014 MHz` (peak audit up to `3172 MHz`) | **`676 MHz`** |
| SoC temperature | higher baseline | **−2–5 °C** |
| Clean charging current (USB attached) | drain / lower | **+31 mA** |
| Kernel `step_wise` thermal trips & battery limits | intact | **100% intact** |
| `uclamp_min` after full reboot | — | **0** (boot trigger verified) |

### Notes

- No thermal protection is disabled: BIG/MID trip points (`85 °C` passive / `120 °C` hot), G3D (`88 °C`), ISP (`95–115 °C`), and battery thermal checks (warm `42 °C` / overheat `50 °C`) remain untouched.
- Leftover Qualcomm/OnePlus thermal files (`horae`, `sys_thermal_config.xml` pointing to a missing `thermal_zone84`) were intentionally left alone for safety.
- Practical tip: record long 4K60 clips with **HEVC (H.265)** instead of H.264 to reduce encoder load and heat (`c2.exynos.hevc.encoder` 4K perf point is available).

---

## Audit Snapshot (Reboot Verification)

After a full `adb reboot` and waiting for `sys.boot_completed=1`:

- **Mount counts:** `MOD60=5`, `AUDIO=3`, `USB_M=2`, `VOL_M=2`.
- **Service stability:** `audioserver`, `android.hardware.audio.service`, `vendor.samsung.hardware.camera.provider@4.0-service_64`, `system_server`, and `surfaceflinger` PIDs identical across checks 3 s apart.
- **Inode checks:** camera provider maps `libexynoscamera3.so` from module inode `42840`; audio HAL maps `audio.primary.exynos2100.so` with matching inode `27296`; no `(deleted)` mappings.
- Use [`tools/verify_reboot.sh`](../tools/verify_reboot.sh) to reproduce these checks on your device.
