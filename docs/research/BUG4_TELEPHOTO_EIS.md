# BUG 4 — FASE 1: Audit Read-Only & Blueprint (4A Telephoto & 4B EIS/VDIS/OIS)

> **Catatan publikasi:** Dokumen riset asli dari workspace lab; penyebutan path `work/...` merujuk arsip dump lokal yang tidak dipublikasikan. Biner OEM (`.apk`/`.so`) tidak didistribusikan.

**Tanggal:** 20 Desember 2026  
**Device:** Samsung Galaxy S21+ 5G (`SM-G996B` / `t2s`, Exynos 2100, ADB `<DEVICE_SERIAL>`)  
**ROM & Root:** ColorOS 17.0.1 (Android 17) + FlopKernel + KernelSU Next  
**Mode:** STRICT READ-ONLY pada device (audit dari 53 artefak di `work/bug4_tele_eis/` + perbandingan `work/telefoto_c2/` & `LaporanTerakhir.md`).  
**Catatan Eksekusi:** Saat audit, OpenCode model gratis (`deepseek-v4.1-flash-free` dan `muse-ember-1.1-free`) terkena `Free usage limit reached` dan device `<DEVICE_SERIAL>` terdeteksi offline. Audit dilakukan penuh dari dump lokal terverifikasi.

---

## 1. Inventaris Artefak yang Diaudit

- **`work/bug4_tele_eis/`**: **53 file** (1.499.605 B), mencakup:
  - Binary & patch: `camera.exynos2100.so` (47.312 B), `camera.exynos2100.patched.so` (47.312 B), `camera_provider_4_0` (21.328 B).
  - Dump & perbandingan: `dumpsys_media_camera_now.txt`, `dumpsys_patch3_telefix.txt`, `dumpsys_comparison.txt`, `mountinfo_end.txt`, `live_baseline_check.txt`, `dmesg_cam.txt`, `getprop_cam_only.txt`, `sensorservice_summary.txt`.
  - Sysfs & HAL decode: `sysfs_rear_clean.txt`, `sysfs_rear_extra.txt`, `caminfo_decode.txt`, `elf_syms_out.txt`, `hal_funcs_summary.txt`, `key_disasm.txt`, `hal_strings_tele_hide_aux.txt`, `hal_strings_vdis_eis_ois.txt`, `unihal_strings.txt`, `eis_ois_libs.txt`.
  - Config & OplusCamera: `unit_config_tele_eis.txt`, `uw_test_pb_features.txt`, `summary_raw.txt`.
- **`work/telefoto_c2/`**: **98 file** (31.972.680 B) — investigasi lama (`dumpsys_media_camera.txt`, `phase2/probe_id_*.log`, `ui_after.png/xml`, `sdk_x/classes.dex`, backup config).

---

## 2. Baseline Mount Aktif (Wajib Dijaga Utuh)

Terverifikasi dari `work/bug4_tele_eis/mountinfo_end.txt` (total 155 entry, tanpa sisa `cfgpatch`/`t2c2`):

- **`coloros_camera_60fps_fix` v1.1 (`MOD60 = 5`):**
  1. `/vendor/lib64/libexynoscamera3.so`
  2. `/odm/etc/camera/config/camera_unit_config`
  3. `/odm/etc/camera/config/camera_unit_feature_config.protobuf`
  4. `/product/framework/coloros-camera-donor/etc/camera/config/camera_unit_config`
  5. `/product/framework/coloros-camera-donor/etc/camera/config/camera_unit_feature_config.protobuf`
- **`coloros_camera_audio_fix` v1.1 (`AUDIO = 3`):**
  1. `/system_ext/lib/liboplusmediaplayerservice.so`
  2. `/vendor/lib/hw/audio.primary.exynos2100.so`
  3. `/my_product/app/OplusCamera/OplusCamera.apk`

---

## 3. Audit & Root Cause **4A — Telephoto (S5KGW2 64MP)**

### Koreksi Kesimpulan Lama (`LaporanTerakhir.md` §3b)
Kesimpulan lama (*"tidak ada sensor telefoto yang diekspos HAL / HAL Limitation"*) **TIDAK LAGI AKURAT**. Bukti keras menunjukkan:
1. **Hardware & Kernel Aktif:**
   - `sysfs_rear_clean.txt` & `sysfs_rear_extra.txt`: `REAR3_CAMINFO` valid dengan OIS (`ISP=INT;CALMEM=Y;...;OIS=Y;VALID=Y;`, module `OVNK515D7150506`), tersedia `ois_gain_rear3`, `ois_supperssion_ratio_rear3`, `rear3_dualcal`, `rear3_afcal`.
   - `dmesg_cam.txt` L3–L8: kernel sukses membaca kalibrasi `camera_rear3_dualcal_show` & `camera_rear2_dualcal_show`.
2. **Driver & Simbol HAL Lengkap:**
   - `elf_syms_out.txt` L8–L11: `libexynoscamera3.so` memuat `ExynosCameraSensorGW2C1/C2` (`0x117b54`) & `ExynosCameraSensorGW2Base` (`0x1446a8`); `hal_strings_tele_hide_aux.txt`: `S5KGW2`, `Tele`.
   - `summary_raw.txt`: `ExynosCameraDeviceInfo` conflicting list punya 13 entri `[0,1,2,3,4,20,21,23,50,51,52,56,58]`.
   - `caminfo_decode.txt` L25–L39 (`getCameraIdInfo`): ID `0,1,2,3,4,20,21,23,50,52,56,58` punya case eksplisit; **ID 5** jatuh ke default `0x117a58`.
3. **Bukti Nyata Ekspos HAL (`camera.exynos2100.patched.so`):**
   - Diff **1 byte** vs stock `camera.exynos2100.so` (47.312 B) pada offset **`0x54d9`: `0x4d → 0xe9`** (`cmp w8, #0x13` → `cmp w8, #0x3a`, menaikkan batas ID dari `19` ke `58`).
   - Di `dumpsys_patch3_telefix.txt`:
     - L75: `static info: 6 devices` (naik dari 5).
     - L3984–L4674: **`device@3.5/legacy/5` = `S5KGW2`** (`Facing: Back`, focal `5.9mm`, OIS `[0 1]`, `4864×3648`, `physicalSize 3.9072×2.9304`, `zoomMapRatio [5.0]`, `zoomRatioRange [1.0 8.0]`, `availableVideoConfigurations int32[192]`).
4. **Hambatan Tersisa (Root Cause):**
   - **CameraService instability:** Pada `dumpsys_patch3_telefix.txt`, L4 menunjukkan `Number of camera devices: 0` dan L13–L72 memperlihatkan loop `ADD/REMOVE device 0..4` terus-menerus — artinya CameraService gagal menstabilkan enumerasi ketika `camera.exynos2100.patched.so` menaikkan batas ID secara mentah.
   - **SDK / OplusCamera mapping gap:** `getprop_cam_only.txt` tidak punya `rear_tele` (hanya `rear_wide=2`, `front_wide=3`). `com.oplus.camera.unit.sdk.jar` (`CameraCharacteristicsHelper.m30sCameraTypeId()`) belum memetakan `rear_tele`. Di `camera_unit_config`, `camera_id_list=["0","1","2","50"]` (donor OP13), meski tabel `mode_type_list.rear_tele`, `usecase_info.multi_case_main_tele`, dan `movie_mode_featureTable.rear_tele` sudah ada.
   - **Status Estimasi 4A:** **`PARTIAL_WORKAROUND`** (bukan `HAL_OR_KERNEL_LOCKED`; sensor & driver ada, tapi butuh stabilisasi enumerasi CameraService + mapping ID di SDK/config).

---

## 4. Audit & Root Cause **4B — Stabilisasi Video (EIS / VDIS / OIS)**

1. **Baseline CameraCharacteristics (`dumpsys_comparison.txt` / `dumpsys_media_camera_now.txt`):**
   - Semua kamera (0..4 & 5): **`android.control.availableVideoStabilizationModes (1001a) = [0]`** (hanya OFF).
   - OIS hanya ada di **ID 0 (`rear_main`)** dan **ID 5 (`S5KGW2`)**: `availableOpticalStabilization = [0 1]`, `samsung.android.lens.info.availableOpticalStabilizationOperationMode = [0 1]`. ID 1/2/3/4 hanya `[0]`.
   - UniHAL **tetap** mengekspor VDIS pada ID 0 & ID 2:
     - `samsung.android.unihal.videoAvailableVdisStreamConfigurations (800d000b): int32[35]` (dimulai `[35 1920 1080 8 30 ...]`).
     - `videoAvailableModes (800d000a): [30 31 50 10]`.
2. **Hardware Gyro & Vendor Libs:**
   - `sensorservice_summary.txt`: HW Gyroscope `LSM6DSO` (`0x02`, maxRate `500Hz`) terdaftar & sehat (0 client saat idle).
   - `eis_ois_libs.txt`: Lengkap (`libeis_core.so`, `libeis_interface.so`, `libvdis.uniplugin@1.0.so`, `libvdis_core.so`, `libvdis_interface.so`).
   - `libexynoscamera3.so` (`hal_funcs_summary.txt`, `key_disasm.txt`): memuat `ExynosCameraPPUniPluginEis`, `ExynosCameraPPUniPluginSWVdis`, serta `setVendorSessionParams` (`0x19ad3c`) yang membaca vendor tag Samsung **`SWVDIS_MODE`**, **`SUPER_VDIS_MODE`**, `RECORDING_MAX_FPS`, `RECORDING_MIN_FPS`, `RECORDING_EXTRA_MODE`, `RECORDING_DR_MODE`.
   - `getHWVdisMode` (`0x29fab8`) cek `getMode(0xc)`; `m_vendorSWVdisMode` (`0x29fafc`) cek `getModeValue(0x1a)`; `isSWVdisSuperSteady` (`0x29b6cc`) cek byte `[x0+0x21c]` & `[x0+0x21d]`.
3. **Config & Java OplusCamera:**
   - `uw_test_pb_features.txt` sudah memiliki feature flags EIS (`com.oplus.feature.video.eis.support`, `super.eis.support`, `super.eis.wide.support`, `front.eis.support`, `configure.video.stabilization`).
   - `unit_config_tele_eis.txt`: `rear_main.video_stabilization` aktif di `1920X1080`, `operation_mode` `super_stabilization = 8028`.
   - `summary_raw.txt`: `VideoMode.java` mengirim AOSP `CONTROL_VIDEO_STABILIZATION_MODE` (`0`/`1`) dan `com.oplus.camera.video.eis.mode` (`2`).
4. **Root Cause 4B:**
   - **Protocol mismatch AOSP ↔ Samsung Vendor HAL:** OplusCamera mengirim AOSP `CONTROL_VIDEO_STABILIZATION_MODE` / vendor Oplus key, sedangkan HAL Exynos2100 mengekspor `availableVideoStabilizationModes=[0]` dan menunggu vendor tag Samsung (`SWVDIS_MODE` / `SUPER_VDIS_MODE`) atau UniHAL VDIS (`1920x1080@30`).
   - Untuk **`ois_mode value(0)`**, perlu uji log live saat merekam apakah OplusCamera mengirim `LENS_OPTICAL_STABILIZATION_MODE=0` atau HAL meresetnya saat `m_vendorSWVdisMode` mati.
   - **Status Estimasi 4B:** **`PARTIAL_WORKAROUND`** (1080p30 EIS/VDIS + OIS berpotensi **`FIXABLE`** lewat bridge `setVendorSessionParams` / config + paksa OIS; 4K60 tetap terbatas tabel UniHAL VDIS `1920x1080@30`).

---

## 5. Rancangan Patch Terpisah Fase 2 (DI ATAS Baseline `coloros_camera_60fps_fix` v1.1)

> **Prinsip:** JANGAN langsung gabungkan 4A & 4B. Uji satu per satu via `su -mm` live bind-mount sementara. **DILARANG** menimpa `OplusCamera_patched.apk` stock atau memutus 5 mount 60fps & 3 mount audio.

### A. Rancangan Patch 4A (Telephoto `S5KGW2` — ID 5)
- **File target eksperimen:**
  - `/vendor/lib64/hw/camera.exynos2100.so` (TIDAK bertabrakan dengan 5 mount 60fps maupun 3 mount audio!).
  - Opsional (setelah enumerasi stabil): `camera_unit_config` (derived dari versi **patched 60fps** `/data/adb/modules/coloros_camera_60fps_fix/files/*_camera_unit_config`, BUKAN stock) + analisis `getCameraIdInfo` di `libexynoscamera3.so` jika ID 5 perlu mapping khusus agar tidak jatuh ke default `0x117a58`.
- **Langkah Fase 2 (saat HP terhubung):**
  1. Cek `logcat` CameraService saat `camera.exynos2100.patched.so` dipasang via `su -mm` untuk mengetahui *tepatnya* ID mana yang membuat CameraService loop `ADD/REMOVE 0..4` (apakah ID `5` gagal `open`, atau `50/52/56/58`, atau konflik `cost=100` di `20/21/23`).
  2. Jika ID `5` stabil tapi tidak bisa diakses sebagai kamera publik, evaluasi mapping ID di `camera.exynos2100.so` (filter agar hanya mengekspos `0,1,2,3,4,5` atau ID tele spesifik, bukan loop sampai `58`) + tambah case ID tele di config/SDK.
- **Risiko:** Tinggi terhadap stabilitas CameraService (pernah menyebabkan `Number of camera devices: 0`). Tidak merusak file audio/60fps karena berada di `camera.exynos2100.so`, namun crash CameraService akan mematikan kamera sementara sampai di-umount.
- **Rollback 4A:**
  ```sh
  su -mm -c 'umount /vendor/lib64/hw/camera.exynos2100.so 2>/dev/null; killall -9 vendor.samsung.hardware.camera.provider@4.0-service_64 cameraserver 2>/dev/null; am force-stop com.oplus.camera'
  ```

### B. Rancangan Patch 4B (EIS / VDIS / OIS pada `rear_main` ID 0)
- **File target eksperimen:**
  - Turunan baru dari `/data/adb/modules/coloros_camera_60fps_fix/files/libexynoscamera3.so` (WAJIB berbasis biner 60fps yang sudah terpasang, bukan biner stock!).
  - Alternatif lebih aman untuk tahap 1: uji *read/log* live `logcat` saat rekam 1080p30 & 4K30/60 dengan mode *Standard* dan *Ultra Steady* (`8028`) untuk memastikan nilai `LENS_OPTICAL_STABILIZATION_MODE`, `CONTROL_VIDEO_STABILIZATION_MODE`, `SWVDIS_MODE`, `SUPER_VDIS_MODE`, dan `ois_mode`.
- **Langkah Fase 2 (saat HP terhubung):**
  1. Tangkap log live saat rekam 1080p30 (sambil gerak) → verifikasi apakah `ois_mode` tetap `0` atau naik ke `102`, dan apakah `setVendorSessionParams` menerima `SWVDIS_MODE=0`.
  2. Uji patch minimal di `libexynoscamera3.so` (cabang terisolasi dari fungsi 60fps):
     - Bridge saat `CONTROL_VIDEO_STABILIZATION_MODE == 1` atau mode `8028` → set `m_vendorSWVdisMode` / `getHWVdisMode` aktif untuk 1080p30 (tanpa mengubah jalur 4K60 `m_initPipes`/`checkPreviewFpsRange`).
     - Pastikan `LENS_OPTICAL_STABILIZATION_MODE` tidak dipaksa `0` saat merekam di ID 0.
  3. Verifikasi dengan video uji (berjalan/lari singkat) + `ffprobe` (cek fps, resolusi, audio 48 kHz stereo tetap aman) + `mountinfo` (`MOD60=5`, `AUDIO=3`).
- **Risiko terhadap Baseline 60fps:** **SEDANG–TINGGI** jika patch `libexynoscamera3.so` menyentuh offset/fungsi yang sama dengan patch 60fps (`m_initPipes`, `fastenAeStable`, `checkPreviewFpsRange`). **Mitigasi:** Patch hanya di area terpisah (`setVendorSessionParams` / `getHWVdisMode` / `m_vendorSWVdisMode`), dan WAJIB uji regresi 4K60 setelah setiap uji EIS/VDIS.
- **Rollback 4B:**
  ```sh
  su -mm -c 'umount /vendor/lib64/libexynoscamera3.so 2>/dev/null; mount --bind /data/adb/modules/coloros_camera_60fps_fix/files/libexynoscamera3.so /vendor/lib64/libexynoscamera3.so; killall -9 vendor.samsung.hardware.camera.provider@4.0-service_64 cameraserver 2>/dev/null; am force-stop com.oplus.camera'
  ```

---

## 6. Checklist Pra-Eksekusi Fase 2
- [ ] Device `<DEVICE_SERIAL>` terhubung via ADB & terverifikasi `MOD60=5`, `AUDIO=3`.
- [ ] Backup hash SHA256 seluruh file di `/data/adb/modules/coloros_camera_60fps_fix/files/` sebelum uji 4B.
- [ ] Uji 4A dan 4B dilakukan terpisah (tidak menumpuk mount eksperimen).
- [ ] Audio Fix v1.1 (AAC 48 kHz stereo) & 4K60fps tetap lolos uji regresi setelah perubahan.
