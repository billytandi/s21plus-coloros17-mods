# Camera 60fps Unlock — HAL Patching and Protobuf/Config Editing

**Module:** `coloros_camera_60fps_fix` v1.1 · **Status:** Verified, reboot-persistent (`MOD60=5`)  
**Scope:** 4K60 and 1080p60 on 1× `rear_main` (Camera ID 0) and 0.5× `rear_wide` (Camera ID 2, IMX563)  
**Target:** Galaxy S21+ 5G (`SM-G996B` / Exynos 2100), ColorOS 17.0.1

## Why Stock ColorOS 17 Blocks 4K60

Three layers gate 60 fps video on this port:

1. **Camera2 public metadata** — `dumpsys media.camera` for Camera 0 showed standard metadata capped at 30 fps:
   - `android.control.aeAvailableTargetFpsRanges`: max `[30 30]` (no range containing 60)
   - `android.scaler.availableMinFrameDurations`: `3840x2160` = `33331760 ns` (30 fps); `1920x1080` = `16665880 ns` (60 fps)
   - `android.control.availableHighSpeedVideoConfigurations`: only up to 1080p240

2. **Config gates** — `camera_unit_config` defaults `rear_main` video to `1920X1080` with `video_60fps="8021"`, and `camera_unit_feature_config.protobuf` does **not** contain `com.oplus.feature.video.4k.60fps.support`. `media_profiles_V1_0.xml` also lists 2160p camcorder profiles at `frameRate="30"`.

3. **Exynos HAL frame-rate handling** — The hardware does advertise 60 fps through Samsung vendor tags:
   - `samsung.android.scaler.availableVideoConfigurations` includes `[3840 2160 60 60 20 0]` and other 60/120 modes
   - `samsung.android.control.effectAeAvailableTargetFpsRanges` = `[10 30][24 60]`
   - `VideoEncoderCap` for HEVC/H.264 allows `3840x2160 @ 60fps`

   However, after the HAL received `ANDROID_CONTROL_AE_TARGET_FPS_RANGE(60-60)`, `ExynosCameraFrameFactoryPreview::m_initPipes` still set the sensor denominator to `30`, selecting a `4032x3024@30` sensor mode. On cold start with `fastenAeStable`, the HAL set `1008x756@120`, then attempted to reset the frame rate with `denominator=0` (ignored by the kernel: `frame rate 0 request is ignored`), leaving `120` stuck and causing `sensor mode(4032x3024@120fps) is not found` / `FLITE setupPipe fail (-38)`. Config-only patching therefore displayed the 60 fps UI option and sent 60 fps requests, but actual recordings remained ~30 fps until the HAL binary was patched.

## Solution Overview

The verified v1.1 module combines **two payload classes** mounted over five stock targets:

1. Patched `libexynoscamera3.so` (`/vendor/lib64/libexynoscamera3.so`) — fixes HAL frame-rate selection/state so 60 fps requests actually run at 60 fps.
2. Patched OplusCamera configs (`/odm/etc/camera/config/` and `/product/framework/coloros-camera-donor/etc/camera/config/`) — exposes the 4K60 / 1080p60 feature flags and settings in the OplusCamera UI and SDK.

## Python Tooling

All scripts live under [`tools/camera-protobuf-patcher/`](../tools/camera-protobuf-patcher/). They operate on **your own** config/HAL files; no proprietary payloads are included.

### 1. `pbscan.py` — minimal protobuf wire inspector

Varint/wire-type parser used by the patcher. Can dump a protobuf message tree without the original `.proto` schema:

```bash
python pbscan.py camera_unit_feature_config.protobuf 2 60
```

### 2. `pb_patch.py` — byte-preserving protobuf feature injection

Adds a single `Feature` entry for `com.oplus.feature.video.4k.60fps.support = true` into:

```text
FeatureTable.camera_feature_table["video_mode"].camera_type_feature_tables[rear_main]
```

It appends one new string-pool entry and one new inner `Feature` message, preserving all existing bytes and structure (no repacking or schema re-serialization):

```bash
python pb_patch.py orig/camera_unit_feature_config.protobuf out.protobuf
```

### 3. `patch_60fps_cfg.py` — combined protobuf + JSON config patcher

Adds two feature keys:

- `com.oplus.feature.video.4k.60fps.support`
- `com.oplus.feature.video.1080p.60fps.support`

It injects both into the protobuf feature table for `rear_main` video mode **and** inserts matching entries in `camera_unit_config`'s `vendor_tag_type_values` JSON object (`"1"`), re-validating the JSON after edit.

Expected layout:

```text
<work_dir>/orig/camera_unit_feature_config.protobuf
<work_dir>/orig/camera_unit_config
<work_dir>/cfgpatch/patch_camera_unit_feature_config.protobuf
<work_dir>/cfgpatch/patch_camera_unit_config
```

```bash
python patch_60fps_cfg.py work/video_4k60
```

### 4. `patch_4k60.py` — ELF branch patch for `libexynoscamera3.so`

Locates the virtual address `0x299074` via the ELF section table and replaces the 32-bit Thumb instruction:

```text
0x35000569  ->  0x1400004b   ; branch to 0x2991a0
```

The script asserts the original instruction matches before writing output, preventing accidental patching of a different firmware version.

```bash
python patch_4k60.py libexynoscamera3.so libexynoscamera3_4k60.so
```

### 5. `apply_cfg60.sh` — quick live bind-mount test

Unmounts previous config mounts, stages the two patched files under `/data/local/tmp/cfgpatch/`, bind-mounts them over both config paths, and force-stops the camera app for a quick UI/live test. This is an **experimental live test helper**; the persistent path is the KernelSU module `modules/camera-60fps-fix/`.

## KernelSU Module (v1.1)

```text
/data/adb/modules/coloros_camera_60fps_fix/
├── module.prop
├── post-fs-data.sh
├── files/
│   ├── libexynoscamera3.so
│   ├── odm_camera_unit_config
│   ├── odm_camera_unit_feature_config.protobuf
│   ├── prod_camera_unit_config
│   └── prod_camera_unit_feature_config.protobuf
└── backup/   # original stock files for rollback (device-local)
```

`post-fs-data.sh` sets `644`/`0:0` ownership and SELinux labels per target, unmounts any stale bind on the same path (anti mount-stack), mounts all five payloads, then kills the camera provider/cameraserver and force-stops `com.oplus.camera` so the provider reloads the patched HAL.

- `odm` copies use `u:object_r:vendor_configs_file:s0`
- `product` copies use `u:object_r:system_file:s0`
- HAL library uses `u:object_r:vendor_file:s0`

## Verification

- **Reboot PASS:** `MOD60=5` mounts in `/proc/self/mountinfo`; no duplicates.
- **Provider maps:** camera provider (`vendor.samsung.hardware.camera.provider@4.0-service_64`) maps `libexynoscamera3.so` with inode matching the module copy (no `(deleted)` mappings).
- **UI:** Stock shows only `720p 30`, `1080p 30`, `4K 30`. With the module active, a `60fps` option appears under 4K.
- **Pipeline:** Logs show `operationMode: 32801` (`0x8021`), `videoSizeType: video_size_4kuhd`, `videoFps: 60`, `setVideoFrameRate: 60`, `setVideoSize: 3840x2160`, `setParamCaptureFps: 60.00`, and HAL receiving `ANDROID_CONTROL_AE_TARGET_FPS_RANGE(60-60)`.
- **Audio safety:** AAC 48 kHz stereo 256 kbps remains intact with Audio Fix v1.1 active.

## Pitfalls

- **Never repack `OplusCamera.apk` with Python `zipfile`.** Recompressing native libraries breaks loading on Android 17 (`UnsatisfiedLinkError: dlopen failed: library ".../OplusCamera.apk!/lib/arm64-v8a/libpreview_show.so" not found`). If an APK must be modified, patch bytes in place (preserve ZIP layout and alignment) or store `.so` entries uncompressed and properly zipaligned.
- Config-only patches are insufficient for real 4K60 recording: the HAL `libexynoscamera3.so` stage is required for actual 60 fps frames.
- Addresses and symbol offsets are specific to this ROM/firmware build. Always re-verify symbols and patched bytes on your own device before applying.
- If you use `media_profiles_V1_0.xml` overrides, mount them only after confirming no duplicate mount exists.
