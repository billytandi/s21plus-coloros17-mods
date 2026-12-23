# Backup Manifest — ColorOS 17 Final Archive (SM-G996B / t2s)

Final backup archive of the Galaxy S21+ 5G running ColorOS 17.0.1 (Android 17) + KernelSU Next, captured on **23 Dec 2026** (UTC+7). This folder publishes the **manifests, checksums, package list, and restore procedure**; the raw archive is attached to the [**GitHub Release `final-archive-2026-12-23`**](https://github.com/billytandi/s21plus-coloros17-mods/releases/tag/final-archive-2026-12-23).

> **Raw archive download (GitHub Release):** the 233 MiB archive contains proprietary OEM binaries (`OplusCamera_patched.apk`, `audio.primary.exynos2100.so`, `liboplusmediaplayerservice.so`, `libexynoscamera3.so`, vendor `.so` files, etc.). It is **not committed to git** (GitHub's 100 MiB per-file limit and to keep the repo clone small) but is hosted as Release assets (up to 2 GiB per file):
>
> | Release asset | Size | SHA-256 |
> |---|---|---|
> | [`kernelsu_modules_final.tar.gz`](https://github.com/billytandi/s21plus-coloros17-mods/releases/download/final-archive-2026-12-23/kernelsu_modules_final.tar.gz) | 244,055,331 bytes | `cb2cfa4c8fd7213bb43cee038bb7e7bdaa92c4c354a577738fa8499972851104` |
> | [`sdcard_backup_final.tar.gz`](https://github.com/billytandi/s21plus-coloros17-mods/releases/download/final-archive-2026-12-23/sdcard_backup_final.tar.gz) | 5,593,796 bytes | `6e632c97499d75f63a246f68936ca3defcb42db5b1db583a808f4b46e4ad7d2b` |
> | [`SHA256SUMS.txt`](https://github.com/billytandi/s21plus-coloros17-mods/releases/download/final-archive-2026-12-23/SHA256SUMS.txt) | 4,049 bytes | — |
> | [`disabled_packages_final.txt`](https://github.com/billytandi/s21plus-coloros17-mods/releases/download/final-archive-2026-12-23/disabled_packages_final.txt) | 1,841 bytes | — |
>
> The archive assets contain OEM binaries — use them only with your own device and legally obtained ROM files, and do not redistribute them separately.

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

## 2. Download & Verify the Raw Archive

Download the assets from the [Release `final-archive-2026-12-23`](https://github.com/billytandi/s21plus-coloros17-mods/releases/tag/final-archive-2026-12-23) into one folder. Without a browser:

```bash
BASE=https://github.com/billytandi/s21plus-coloros17-mods/releases/download/final-archive-2026-12-23
curl -L -O "$BASE/kernelsu_modules_final.tar.gz"
curl -L -O "$BASE/sdcard_backup_final.tar.gz"
curl -L -O "$BASE/SHA256SUMS.txt"
curl -L -O "$BASE/disabled_packages_final.txt"

# Verify tarballs (expected hashes in release-assets.sha256.txt):
sha256sum kernelsu_modules_final.tar.gz sdcard_backup_final.tar.gz

# Extract the sdcard bundle so the layout matches SHA256SUMS.txt:
tar -xzf sdcard_backup_final.tar.gz
```

On Windows (PowerShell): `curl.exe -L -O "<asset-url>"` or download from the release page, then `Get-FileHash -Algorithm SHA256 kernelsu_modules_final.tar.gz`.

From the directory containing `sdcard_backup/` and `SHA256SUMS.txt`:

```bash
sha256sum -c SHA256SUMS.txt
```

Expected: 31 lines `OK` — 2 root files (`disabled_packages_final.txt`, `kernelsu_modules_final.tar.gz`) + 29 `sdcard_backup/` files. The 5 per-module `SHA256SUMS.txt` files inside `sdcard_backup/` are not listed because the archive generator excludes every file named `SHA256SUMS.txt`. Asset-level hashes: [`release-assets.sha256.txt`](release-assets.sha256.txt).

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

1. **Download & verify archive** from the Release (section 2 above): extract `sdcard_backup_final.tar.gz` and run `sha256sum -c SHA256SUMS.txt`.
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
- Backup verification data: this folder (`SHA256SUMS.txt`, manifests, `disabled_packages_final.txt`, `release-assets.sha256.txt`).
- Raw archive assets: [Release `final-archive-2026-12-23`](https://github.com/billytandi/s21plus-coloros17-mods/releases/tag/final-archive-2026-12-23).
