# Audio HAL Patching — Fixing ColorOS 17 Video Recording Audio on Exynos 2100

**Module:** `coloros_camera_audio_fix` v1.1 · **Status:** Verified, reboot-persistent (`AUDIO=3`)  
**Target device:** Galaxy S21+ 5G (`SM-G996B` / `t2s`, Exynos 2100) running ColorOS 17.0.1 (Android 17) with KernelSU Next

## Symptom

On the ColorOS 17 port, video recordings made with OplusCamera suffered from distorted / broken audio. The camera path forced a camcorder capture format that the Exynos audio HAL could not deliver cleanly (`24-bit, 4-channel`), while the audio policy path also had incompatible parameters from the ported media stack.

## Root Cause

Three independent mismatches exist in the ported ColorOS 17 stack:

1. **Audio HAL camcorder format override** — In `/vendor/lib/hw/audio.primary.exynos2100.so`, the recording helpers `get_rec_format` and `get_rec_multi_mic` force camcorder captures into a 24-bit 4-channel layout. Setting `skip_format_convert=1` behavior is desired: record through the normal PCM path (16-bit, 2-channel, 48 kHz), just like the stock Voice Recorder path.
2. **OplusCamera microphone type check** — The app queries a mic-type flag (`OCAM_Util`, mic type 15) that does not match the ported audio stack and degrades the recording configuration.
3. **OZO audio effect parameter failure** — `liboplusmediaplayerservice.so` forwards an unsupported `setParameters` payload (returns `-22`) through the media player service, interfering with the recording pipeline.

## Thumb-16 HAL Patch

The two helper functions in `audio.primary.exynos2100.so` are small ARM Thumb functions. They were patched in-place to return zero immediately using the standard **Thumb-16** epilogue:

```asm
00 20 70 47    ; movs r0, #0
               ; bx   lr
```

Applied at:

| Symbol | Virtual address | Original intent | Patched behavior |
|---|---|---|---|
| `get_rec_format` | `0x27998` | Force camcorder 24-bit 4-ch format | Return `0` → disable forced format conversion |
| `get_rec_multi_mic` | `0x279ec` | Force multi-mic routing | Return `0` → use normal 2-channel record path |

Because both functions return `0`, the HAL keeps the default camcorder PCM path instead of forcing the incompatible 4-channel 24-bit capture format.

### Verification

- Recording output from OplusCamera verified as **AAC 48 kHz stereo 256 kbps**, with HAL audio parameters `PCM_Format(0) Channel(2)` and **0% clipping**.
- The patch is byte-for-byte deterministic and stored as a pre-patched HAL binary inside the KernelSU module (`/data/adb/modules/coloros_camera_audio_fix/audio.primary.exynos2100.so`), bind-mounted over `/vendor/lib/hw/audio.primary.exynos2100.so`.
- **Do not rebuild `OplusCamera_patched.apk` from stock or replace it carelessly** — the patched APK bypasses the `OCAM_Util` mic-type-15 path and is part of the working baseline.

## Module Layout and Boot Flow

```text
/data/adb/modules/coloros_camera_audio_fix/
├── module.prop
├── post-fs-data.sh
├── apply_late.sh
├── audio.primary.exynos2100.so        # patched HAL lib (0644, vendor_file)
├── liboplusmediaplayerservice.so      # patched OZO bypass
└── OplusCamera_patched.apk            # patched app (never mount from /data/local/tmp)
```

Boot sequence on this port:

1. `/odm/etc/init/zz_camera_audio_fix.rc` triggers `/data/adb/coloros_camera_audio_fix/boot_apply.sh` after `sys.boot_completed=1`.
2. `boot_apply.sh` runs `/data/adb/ksud post-fs-data`, executing module `post-fs-data.sh`.
3. `post-fs-data.sh`:
   - bind-mounts `liboplusmediaplayerservice.so` over `/system_ext/lib/liboplusmediaplayerservice.so` and kills `mediaserver`;
   - bind-mounts the patched HAL over `/vendor/lib/hw/audio.primary.exynos2100.so`;
   - restarts `vendor.audio-hal` and `audioserver` so the patched binary is loaded;
   - spawns `apply_late.sh` detached.
4. `apply_late.sh` waits for `sys.boot_completed=1` (up to 180 s), waits 3 s for PackageManager scanning, then bind-mounts `OplusCamera_patched.apk` over `/my_product/app/OplusCamera/OplusCamera.apk`. It also re-checks the audio HAL mount and restarts the audio stack if missing.

### Critical Android 17 Mount Rules

- **Use `su -mm`** for any live bind-mount or test that must be visible to `audioserver` and `cameraserver`. `su -c` mounts stay in a private namespace.
- Keep patched APKs inside the module directory with `chmod 644` and proper SELinux context (`u:object_r:shell_data_file:s0` per module inventory). **Never bind-mount an APK from `/data/local/tmp/`** — Android 17 rejects writable dex files with `SecurityException`.
- File modes/contexts used for this module: `0644`, owner `0:0`; HAL lib context `u:object_r:vendor_file:s0`; media player lib and APK `u:object_r:shell_data_file:s0`.

## Reversibility

- Disable `/data/adb/modules/coloros_camera_audio_fix` (create `disable`) and reboot; the boot trigger skips applying mounts and stock files are used again.
- For live testing, unmount the three targets inside `su -mm`, kill `mediaserver`, restart `vendor.audio-hal` + `audioserver`, and force-stop `com.oplus.camera`.
- No partition block is written; all changes disappear when the module is disabled and the device reboots.

## Notes for Porting

- If you port this fix to another Exynos 2100 build, re-locate `get_rec_format` and `get_rec_multi_mic` in your own `audio.primary.exynos2100.so` (addresses may differ across ROM/firmware revisions) and verify the target bytes before patching.
- Keep a backup of the stock `.so` and confirm the SHA-256 of both original and patched binaries on your own device.
- The patch only changes the camcorder capture format; media playback, voice calls, and speaker tuning are untouched.
