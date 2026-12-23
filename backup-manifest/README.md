# Backup Manifest — ColorOS 17 Final Archive (SM-G996B / t2s)

Private local archive of the final capture of the Galaxy S21+ 5G running ColorOS 17.0.1 (Android 17) + KernelSU Next, taken on **23 Dec 2026** (UTC+7). This folder publishes the **manifests, checksums, package list, and restore procedure** only.

> **Why no raw archive is hosted:** the 233 MiB local archive contains proprietary OEM binaries (`OplusCamera_patched.apk`, `audio.primary.exynos2100.so`, `liboplusmediaplayerservice.so`, `libexynoscamera3.so`, `liboplus...`, vendor `.so` files, etc.). In line with the repo's proprietary notice and security audit, **no OEM `.apk`, `.so`, `.ko`, `.jks`, or firmware images are committed to GitHub**. Use your own legally obtained device/ROM files and the scripts in this repository to generate patched payloads. The manifests here let anyone verify a local archive and understand exactly what was backed up.

---

## 1. Archive Contents (local `backup/coloros17_final_archive/`)

| Item | Size / Count | Notes |
|---|---|---|
| `kernelsu_modules_final.tar.gz` | **244,055,331 bytes** (~233 MiB), 66 tar entries | Full `/data/adb/modules/` snapshot preserving ownership, mode, SELinux-relevant structure: 7 active modules + binaries/patch files + scripts. |
| `sdcard_backup/` | **34 files** | Pulled from `/sdcard/Documents/backup/` (60fps, thermal, torch tile, USB audio, volume curve backups + SHA256SUMS). |
| `disabled_packages_final.txt` | **59 packages** | `pm list packages -d` output at final state (30 Tier-1 + 29 CN debloat). |
| `SHA256SUMS.txt` | **31 entries** | SHA-256 of all archive files (forward-slash paths, usable with `sha256sum -c`). |

### Modules included in `kernelsu_modules_final.tar.gz`

1. `coloros_camera_audio_fix` v1.1 — `AUDIO=3` mounts; video audio AAC 48 kHz stereo 256 kbps.
2. `coloros_camera_60fps_fix` v1.1 — `MOD60=5` mounts; 4K60/1080p60 unlocked on 1× & 0.5×.
3. `coloros_quickshare_fix` v1.0 — `oplus_google_cn_gms_features.xml` (Quick Share CN→GMS).
4. `coloros_screenrecord_fix` v1.0 — live-verified, **post-reboot verification pending** (`debug.sf.enable_hwc_vds=false`, `recording_settings_frame_rate=0`).
5. `coloros_thermal_uclamp_fix` v1.0 — `uclamp_min 0`, `rt 128`, `max 1024`.
6. `coloros_usb_audio_fix` v1.0 — `USB_M=2` XML policies; physical DAC test pending.
7. `coloros_volume_curve_fix` v1.3 (`versionCode=4`) — `VOL_M=2`: `default_volume_tables.xml` + `mixer_gains.xml` (+3 dB CS35L41).

See full manifests: [`kernelsu_modules_final.manifest.txt`](kernelsu_modules_final.manifest.txt) and [`sdcard_backup.manifest.txt`](sdcard_backup.manifest.txt).

---

## 2. Verify a Local Archive

From the directory containing the archive (`backup/coloros17_final_archive/` with `SHA256SUMS.txt`):

```bash
sha256sum -c SHA256SUMS.txt
```

Expected: 31 lines `OK` — 2 root files (`disabled_packages_final.txt`, `kernelsu_modules_final.tar.gz`) + 29 `sdcard_backup/` files. The 5 per-module `SHA256SUMS.txt` files inside `sdcard_backup/` are not listed because the archive generator excludes every file named `SHA256SUMS.txt`.

Or PowerShell on Windows:

```powershell
Get-Content .\SHA256SUMS.txt | ForEach-Object {
  $hash, $rel = $_ -split '  ', 2
  $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $rel).Hash
  "{0}  {1}" -f ($(if ($actual -eq $hash) { 'OK' } else { 'FAIL' })), $rel
}
```

Compare the published `SHA256SUMS.txt` in this folder with your local copy; they are identical except path separators normalized to `/`.

---

## 3. Restore Procedure (same model + ColorOS 17.0.1 port only)

> **Warning:** the archive contains patched device/ROM-specific binaries. Restoring it onto a different ROM build or model can bootloop or break camera/audio. Only restore on the matching SM-G996B / t2s ColorOS 17.0.1 port (PJZ110-based) and keep a stock backup.

1. **Verify archive** with `sha256sum -c SHA256SUMS.txt` (above).
2. **Restore modules** (preserves layout/permissions from tar; run in global namespace):
   ```bash
   adb push kernelsu_modules_final.tar.gz /data/local/tmp/
   adb shell "su -mm -c 'tar -xzf /data/local/tmp/kernelsu_modules_final.tar.gz -C /data/adb'"
   adb shell "su -mm -c 'ls -la /data/adb/modules'"
   adb shell "su -mm -c 'rm -f /data/local/tmp/kernelsu_modules_final.tar.gz'"
   ```
   Then reboot and verify mounts (`MOD60=5`, `AUDIO=3`, `USB_M=2`, `VOL_M=2`), `uclamp_min=0`, `sched_util_clamp_min_rt_default=128`, `debug.sf.enable_hwc_vds=false`, `recording_settings_frame_rate=0`.
3. **Restore SDCard backups:**
   ```bash
   adb push sdcard_backup/. /sdcard/Documents/backup/
   ```
4. **Restore debloat state (optional):** the 59 disabled packages are listed in [`disabled_packages_final.txt`](disabled_packages_final.txt). Apply with `pm disable-user --user 0 <pkg>` per package, or use [`debloat-cn/`](../debloat-cn/README.md) for the 29 CN additions. Rollback with `pm enable --user 0 <pkg>`.
5. **Verify:** run [`tools/verify_reboot.sh`](../tools/verify_reboot.sh) and check the checklist in [`docs/HANDOVER_FINAL.md`](../docs/HANDOVER_FINAL.md). If anything fails, disable modules and reboot, or follow [`ROLLBACK_TO_STOCK.md`](https://github.com/billytandi/coloros17-galaxy-s21-plus/blob/main/docs/ROLLBACK_TO_STOCK.md).

## 4. Published Companion Material

- Module source & scripts: [`modules/`](../modules/)
- Research & final reports: [`docs/HANDOVER_FINAL.md`](../docs/HANDOVER_FINAL.md), [`docs/STATUS_FINAL.md`](../docs/STATUS_FINAL.md), [`docs/research/`](../docs/research/)
- Debloat scripts & lists: [`debloat-cn/`](../debloat-cn/)
- Backup verification data: this folder (`SHA256SUMS.txt`, manifests, `disabled_packages_final.txt`).
