# Laporan Status Akhir Oprek — Samsung Galaxy S21+ 5G Exynos (SM-G996B / t2s)

> **Status:** PROYEK DITUTUP — sinkron dengan [`HANDOVER_FINAL.md`](HANDOVER_FINAL.md) / `HANDOVER_2026-12-20_COMPLETE.md` (update 22 Desember 2026).  

## 1. Lingkungan & Baseline Device (JANGAN DIAGNOSA ULANG)
- **Device:** Samsung Galaxy S21+ 5G Exynos (`SM-G996B` / `t2s`, Exynos 2100, serial ADB `<DEVICE_SERIAL>`).
- **ROM:** Port ColorOS 17.0.1 (OnePlus 13 / Android 17) + FlopKernel `5.4.302-Floppy-v1.1.2-KN`.
- **Root:** **KernelSU Next** (`uid=0`). Live bind-mount untuk service sistem **WAJIB** via `su -mm` (bukan `su -c`).
- **Boot trigger:** `/odm/etc/init/zz_camera_audio_fix.rc` → `/data/adb/coloros_camera_audio_fix/boot_apply.sh` → `/data/adb/ksud post-fs-data` (seluruh 7 modul punya `post-fs-data.sh`).
- **Lingkungan Linux:** Aset stock `G996B-root` (backup firmware `G996BXXUJHZF2` + 13 partisi) disimpan di lingkungan Linux privat (tidak dipublikasikan) — read-only, jangan sentuh.
- **Arsip final PC:** `backup/coloros17_final_archive/` (lihat §5; manifes publik di [`backup-manifest/`](../backup-manifest/README.md)).

## 2. Status Penutupan Final (Sinkron dengan `handover.md`)

| Target | Status Akhir | Ringkasan |
|---|---|---|
| **Camera Audio Fix v1.1** (`coloros_camera_audio_fix`) | **STABIL & VERIFIED (reboot PASS)** | `AUDIO=3` target; AAC 48 kHz stereo 256 kbps, 0% clipping. Jangan timpa `OplusCamera_patched.apk` dengan APK stock. |
| **Camera 60fps & 0.5× v1.1** (`coloros_camera_60fps_fix`) | **STABIL & VERIFIED (reboot PASS)** | `MOD60=5`; **4K60 & 1080p60** terbuka di 1× dan 0.5× setelah patch `libexynoscamera3.so` + config/protobuf. |
| **Bug 1 — Type-C DAC/AUX** (`coloros_usb_audio_fix` v1.0) | **MODULE READY, PENDING USER DAC TEST** | `USB_M=2`; port USB Device/Headset Out/In + USB Host Out aktif di `dumpsys media.audio_policy`. Uji colok DAC Vention fisik (tanpa kabel PC) masih menunggu user. |
| **Bug 2 — Flash Brightness** | **PARTIAL_WORKAROUND** | APK QS Tile `SenterLevel` **v1.7** (`com.billy.torchlevel`): 5-step LED 60–200 mA, 0% black seam, 0% idle drain. |
| **Bug 3 — Kurva Volume Tidak Linear** (`coloros_volume_curve_fix` **v1.3**, `versionCode=4`) | **FIXED_VERIFIED (reboot PASS)** | `VOL_M=2`: `default_volume_tables.xml` (kurva 5-titik, 50% = -7.5 dB) + `mixer_gains.xml` CS35L41 (`817→841`, +3 dB). |
| **Bug 4A — Telefoto** | **SKIPPED_BY_USER / HAL-SDK LIMITATION** | Sensor `S5KGW2` 64MP & driver ADA **ada** di perangkat, tetapi enumerasi CameraService + SDK/config OplusCamera tidak punya jalur `rear_tele`; paksa Camera ID 5 membuat CameraService tidak stabil. |
| **Bug 4B — EIS/VDIS** | **SKIPPED_BY_USER / PROTOCOL MISMATCH** | OplusCamera mengirim AOSP `CONTROL_VIDEO_STABILIZATION_MODE`; HAL Exynos menunggu vendor tag Samsung `SWVDIS_MODE`/`SUPER_VDIS_MODE`. OIS kamera utama tetap aktif. |
| **Bug 5 — Thermal / Idle Drain** (`coloros_thermal_uclamp_fix` v1.0) | **FIXED_VERIFIED (reboot PASS)** | `post-fs-data.sh` → `service.sh`; `uclamp_min 1024→0`, `rt 1024→128`, `max=1024`; X1 idle `2912→533 MHz`, MIF `1014→676 MHz`, SoC turun 2–5°C, +31 mA. |
| **Debloat CN (22 Des)** | **APPLIED (reversible, tanpa modul)** | **30 → 59 paket disabled** (29 paket CN tambahan `OK`; `lockassistant` ditolak sistem; `htms_sandboxed` tidak terpasang). Rollback: `pm enable --user 0 <pkg>`. |
| **Screen Recorder Fix v1.0** (`coloros_screenrecord_fix`) | **LIVE VERIFIED — BELUM REBOOT** | `debug.sf.enable_hwc_vds=false` + `recording_settings_frame_rate=0` (Dynamic VFR): 61–62 → 78–83 fps avg, scroll 95–119 fps, frame unik ~2×. **Belum diuji pasca-reboot.** |

## 3. Koreksi Klaim Lama (Tidak Lagi Berlaku)
- **"4K60 IN PROGRESS / 30.006 fps"** — itu hasil antara sebelum fix; status final: **4K60 & 1080p60 sudah terverifikasi pasca-reboot** via `coloros_camera_60fps_fix` v1.1 (`MOD60=5`).
- **"Tidak ada sensor telefoto"** — **salah**; `S5KGW2` 64MP + driver ADA ada. Yang tidak ada adalah pemetaan `rear_tele` di enumerasi HAL/SDK/config OplusCamera. Target 4A/4B ditutup sebagai `SKIPPED_BY_USER` (limitasi HAL/SDK).
- **Target 0.5× / EIS 1× / antrean terbuka** — tidak ada antrean terbuka; seluruh target sudah selesai atau ditutup sesuai keputusan user.
- **Temp mount `cfgpatch` / rotasi terkunci** — tidak ada lagi; baseline hanya modul KernelSU permanen (angka mount di `handover.md` §3.1/§6).

## 4. Catatan Jujur Screen Recorder Fix (22 Des)
- Akar masalah: `recording_settings_frame_rate=60` memilih `FixedVideoRecorder` (pacer 60 Hz + copy RGBA). Nilai `0` memilih `DynamicVideoRecorder` (VFR, VDS langsung ke encoder).
- Modul terpasang di `/data/adb/modules/coloros_screenrecord_fix/` (tanpa bind-mount, `SRFIX=0`), terverifikasi live (`frame_rate=0`, `hwc_vds=false`), tetapi **belum diuji pasca-reboot**.
- **Limitasi App Drawer:** `backgroundBlurRadius=180` memicu **35,4% frame duplikat** dan **stall puncak 1,04 detik**; fix ini tidak menghilangkan beban blur komposisi UI. Jangan klaim screen recording mulus sempurna.
- `debug.sf.enable_hwc_vds=true` gagal total di port ini (userspace repeater Samsung `remotedisplay` tidak terpasang) → rekaman 0 byte; pertahankan `false`.
- Rollback: `su -mm -c 'sh /data/adb/modules/coloros_screenrecord_fix/rollback_screenrecord_fix.sh'` (tambah `--remove` untuk hapus total).
- Riset lengkap: `work/screenrecord/FINAL_REPORT.md` dan repo `docs/SCREEN_RECORDER_RESEARCH.md`.

## 5. Restore One UI & Arsip Final
- **Panduan restore resmi:** [`ROLLBACK_TO_STOCK.md`](https://github.com/billytandi/coloros17-galaxy-s21-plus/blob/main/docs/ROLLBACK_TO_STOCK.md) — revert modul per-modul, atau restore penuh One UI stock via Odin/`odin4` (`BL + AP + CP + CSC` khusus **SM-G996B**). Flash stock menghapus data & root; backup dulu.
- **Arsip final PC:** `backup/coloros17_final_archive/` berisi:
  - `kernelsu_modules_final.tar.gz` (244.055.331 byte / ~233 MiB; seluruh 7 modul + biner/APK patch);
  - `sdcard_backup\` (34 file backup `/sdcard/Documents/backup/`);
  - `disabled_packages_final.txt` (59 paket disabled);
  - `SHA256SUMS.txt` (31 entri SHA-256).
- **Dokumen:** `handover.md` ≡ `HANDOVER_2026-12-20_COMPLETE.md`.

## 6. Langkah Berikutnya (Opsional Sebelum Wipe)
1. Jika ingin menutup status pending reboot Screen Recorder: `adb reboot` → verifikasi `hwc_vds=false`, `frame_rate=0`, log `coloros_screenrecord_fix.log`, baseline mount (`MOD60=5`, `USB_M=2`, `VOL_M=2`), 1 rekaman uji non-zero.
2. Uji fisik DAC Vention Type-C (tanpa kabel PC) untuk menutup Bug 1.
3. Setelah itu HP aman di-wipe / pindah ke custom ROM berikutnya; arsip PC sudah lengkap dan terverifikasi checksum.
