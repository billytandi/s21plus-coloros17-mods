# Screen Recorder Fix & Research — ColorOS 17.0.1 (SM-G996B / t2s)

Research summary for the ColorOS 17 Screen Recorder on the Galaxy S21+ 5G (Exynos 2100, KernelSU Next). Companion module: [`modules/screenrecord-fix/`](../modules/screenrecord-fix/).

> **Status honesty:** the module is **live-verified** (`recording_settings_frame_rate=0`, `debug.sf.enable_hwc_vds=false`, recording non-zero and ~2× unique frames during scroll) but **has not been verified after a full reboot** at the time of writing. One UI limitation remains: the App Drawer blur still causes duplicate frames and a peak stall (see below).

---

## 1. Root Cause — Fixed 60 Hz Pacer vs Dynamic VFR

ColorOS Screen Recorder behavior is selected by `Settings.System recording_settings_frame_rate`:

| Setting | Recorder path | Behavior |
|---|---|---|
| `60` (UI option "High / 60") | `FixedVideoRecorder` (`FixedRenderTask`, 60 Hz pacer + RGBA ImageReader→ImageWriter copy per tick) | ~61–62 fps average, median 16.0 ms, 62–63 fps during scroll, only ~41–62 unique frames/s. |
| `0` (UI option "Dynamic frame rate") | `DynamicVideoRecorder` (VFR; VirtualDisplay surface goes straight to encoder, `mFrameRate=120`) | ~78–83 fps average, median 8.7–8.9 ms, 95–119 fps during scroll, ~79–107 unique frames/s (≈2×). |

Codec/bitrate is unchanged in quality tier: H.264 Baseline L3.1, 1080×2400, ~11.3–14.2 Mbps, AAC 48 kHz mono.

### Live verification (8× swipe Settings 120 ms, start/stop via QS tile; ffprobe + MAD gray 108×240)

| Metric | Before (`frame_rate=60`, Fixed) | After (`frame_rate=0`, VFR/Dynamic) |
|---|---|---|
| Avg fps entire clip (6.2–6.4 s) | 61.25 / 61.63 fps | 78.66 / 82.24 / 83.12 fps |
| Median frame delta | 16.0 ms (p95 18.6–18.8) | 8.7–8.9 ms (p95 13.6–16.6) |
| Frames in full-scroll seconds (3 s / 4 s) | 62–63 fps | 95–119 fps |
| Duplicate frames in scroll seconds | 11–35% | 11–17% |
| Unique frames (ACTIVE, MAD>0.5) | ~41–62 fps | ~79–107 fps (≈2×) |

---

## 2. HWC Virtual Display (`debug.sf.enable_hwc_vds`) — Keep `false`

- Hardware VDS (`debug.sf.enable_hwc_vds=true` → Exynos repeater/HWC) **cannot work on this port** as-is.
- Kernel driver, device node `/dev/repeater`, SELinux label, and ueventd entries exist, but the Samsung **userspace client** (`remotedisplay`/WFD) that opens `/dev/repeater`, maps 3 dma-bufs and starts the context is **not installed** in ColorOS. No ELF/APK on the device references `/dev/repeater`.
- Forcing `debug.sf.enable_hwc_vds=true` makes the virtual display fail and recordings come out **0 bytes**.
- With `false`, SurfaceFlinger composes the virtual display through the GPU (RenderEngine Ganesh / Mali-G78). GPU missed frame count stays 0; the GPU is not overloaded (busy ~19% average, 62–67% peak).
- Enabling HWC VDS would require porting the userspace repeater client/daemon — high-risk work not performed.

---

## 3. Module: `coloros_screenrecord_fix` v1.0

Location: `/data/adb/modules/coloros_screenrecord_fix/` (no bind-mounts, `SRFIX=0`).

| File | Role |
|---|---|
| `module.prop` | Module metadata (v1.0, versionCode 1). |
| `system.prop` | Sets `debug.sf.enable_hwc_vds=false`. |
| `post-fs-data.sh` | Ensures `debug.sf.enable_hwc_vds=false` via `resetprop` (fallback `setprop`) early in boot. |
| `service.sh` | Late-start: waits for `sys.boot_completed=1` + 5 s, enforces `settings put system recording_settings_frame_rate 0`, starts `watcher.sh`. |
| `watcher.sh` | Checks every 60 s and re-applies `frame_rate=0` if the recorder UI/app overwrites it. Does not interrupt an in-progress recording. |
| `rollback_screenrecord_fix.sh` | Stops watcher, restores `recording_settings_frame_rate=60`, writes `disable` (or removes module with `--remove`). |

Log: `/data/local/tmp/coloros_screenrecord_fix.log`.

### Install / Enable

Copy the module directory to `/data/adb/modules/coloros_screenrecord_fix/` (or flash it via KernelSU Next Manager), then reboot. Verify after boot:

```bash
adb shell "su -mm -c 'getprop debug.sf.enable_hwc_vds; settings get system recording_settings_frame_rate'"
# expected: false / 0
```

### Rollback

```bash
adb shell "su -mm -c 'sh /data/adb/modules/coloros_screenrecord_fix/rollback_screenrecord_fix.sh'"
# add --remove to delete the module directory entirely
```

---

## 4. Honest Limitations

### 4.1 App Drawer blur (`backgroundBlurRadius=180`)
- The Screen Recorder Fix only changes frame pacing/settings (Fixed → Dynamic VFR). It does **not** remove UI blur composition.
- In the App Drawer/launcher, `backgroundBlurRadius=180` produces **35.4% duplicate frames** and a **peak stall of 1.04 seconds** during recording. Do not claim perfectly smooth recording in blurred launcher/App Drawer scenes.

### 4.2 On-screen jank
- On-screen `gfxinfo` jank is bimodal across runs (0.65–15.5% depending on run) in both Fixed and VFR modes. It is not caused by thermal throttling (46–48 °C, cooling devices active), not consistently improved by thread renice, and the panel stays at 120 Hz.
- Disabling window blurs does not help Settings (Settings has no blur layer). Forcing 60 Hz via `min_refresh_rate`/`peak_refresh_rate` is overridden back to 120 Hz by ColorOS when Settings launches.
- The exact root cause of high-jank runs (~12–15%) was not isolated.

### 4.3 Pending post-reboot verification
- At handover, the module was installed and live-tested, and `service.sh`/`watcher.sh` were tested manually, but **full reboot with the module active was not yet verified**. After reboot, confirm:
  - `getprop debug.sf.enable_hwc_vds` = `false`
  - `settings get system recording_settings_frame_rate` = `0`
  - `coloros_screenrecord_fix.log` shows post-fs-data, service and watcher entries
  - baseline mounts remain intact (`MOD60=5`, `USB_M=2`, `VOL_M=2`)
  - one test recording is saved and non-zero.
