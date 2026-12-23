# Bug 2 — Analisis Akar Masalah: Flash Video Tanpa Kontrol Level Brightness (Fase 1, Read-Only)

> **Catatan publikasi:** Dokumen riset asli dari workspace lab; penyebutan path `work/...` merujuk arsip dump lokal yang tidak dipublikasikan. Biner OEM (`.apk`/`.so`) tidak didistribusikan.

- **Device:** Samsung Galaxy S21+ 5G (`SM-G996B` / `t2s`, Exynos 2100, ADB `<DEVICE_SERIAL>`)
- **ROM/Root:** ColorOS 17.0.1 (port OnePlus 13 / Android 17) + KernelSU Next
- **Status Fase 1:** Selesai (strictly read-only; tidak ada perubahan file, mount, atau restart service di device).
- **Catatan Koneksi:** `<DEVICE_SERIAL>` terputus dari USB di akhir sesi sehingga `props_settings_flash.txt` gagal (`device not found`), tetapi data `getprop`/`settings` flashlight & torch sudah tertangkap sebelumnya di qs_vs_cam_flash.txt.

## 1. Baseline Device (Read-Only Verified)
Sumber: mountinfo_check.txt (155 baris mountinfo):
- **`coloros_camera_60fps_fix` (MOD60 = 5 bind-mount aktif):**
  - `/vendor/lib64/libexynoscamera3.so`
  - `/odm/etc/camera/config/camera_unit_config` & `camera_unit_feature_config.protobuf`
  - `/product/framework/coloros-camera-donor/etc/camera/config/camera_unit_config` & `camera_unit_feature_config.protobuf`
- **`coloros_camera_audio_fix` (AUDIO = 3 bind-mount aktif):**
  - `/system_ext/lib/liboplusmediaplayerservice.so`
  - `/vendor/lib/hw/audio.primary.exynos2100.so`
  - `/my_product/app/OplusCamera/OplusCamera.apk` (`OplusCamera_patched.apk`)
- Tambahan: `coloros_quickshare_fix` (1 mount). Tidak ada modul/file di luar ruang lingkup yang disentuh.

## 2. Temuan Per Lapisan

### A. Hardware & Sysfs Kernel (`s2mpb02-led`) — SANGGUP 15 LEVEL
Sumber: _sysfs_ls.txt, _sysfs_vals.txt, dmesg_flash.txt, _local_deep_analysis.txt:
- Driver PMIC LED: `s2mpb02-led` (`i2c-10/10-0059/s2mpb02-led.2.auto`).
- `/sys/class/leds/leds-sec1`: `brightness=0`, `max_brightness=15` (`root:root`, `0644`/`0444`).
- `/sys/class/leds/torch-sec1`: `brightness=0`, `max_brightness=15` (`root:root`, `0644`/`0444`).
- `/sys/class/camera/flash/rear_flash`: `cameraserver:system`, `0660`, `u:object_r:sysfs_camera_writable:s0`, nilai terbaca **`15`** (max).
- `/sys/class/camera/flash/flash_state`: `cameraserver:system`, `0444`, `u:object_r:sysfs_camera_flash_file:s0`, nilai terbaca `0`.
- `dmesg` mencetak **5x**: `[LED] s2mpb02_show , MAX STEP TORCH_LED:15`.
- *Catatan koreksi `1001..1010`:* String `1001`, `1002`, `1004`, `1006`, `1009` ada di `.rodata` `camera.exynos2100.so`, tetapi posisinya berada di dekat log non-torch (`camera device ID can't be reset`, `acquireResource`, `Invalid camera ID`). **Belum terkonfirmasi** sebagai kode level torch Samsung di ROM ini tanpa disassembly ARM64 (`capstone`/`objdump` tidak tersedia di host); sebaliknya kernel `s2mpb02` secara eksplisit melaporkan skala **1..15** (`max_brightness=15`).

### B. Camera2 HAL & Provider (`libexynoscamera3.so` & `camera.exynos2100.so`) — BOTTLENECK UTAMA #1
Sumber: dumpsys_flash_filtered.txt, _details.txt:
- `dumpsys media.camera` pada **Camera ID 0 (`legacy/0`)**:
  - `android.flash.info.available (50000)` = `TRUE`
  - **`android.flash.info.strengthMaximumLevel (50002)` = `1`**
  - **`android.flash.info.strengthDefaultLevel (50003)` = `1`**
  - `android.flash.singleStrengthMaxLevel (40007)` = `1`, `Default (40008)` = `1`
  - `android.flash.torchStrengthMaxLevel (40009)` = `1`, `Default (4000a)` = `1`
- Camera ID 1, 2, 3, 4: `available = FALSE`, semua max/default strength = `1`.
- Vendor tag `samsung.android.*`: tidak ada tag flash/torch strength yang diekspor.
- Analisis biner `work/video_4k60/libexynoscamera3.so` (3.512.696 B):
  - **0 hit** string: `FLASH_STRENGTH`, `TORCH_STRENGTH`, `SINGLE_STRENGTH`, `torch_strength`, `strengthMaximum`, `strengthDefault`.
  - Satu-satunya string `FLASH_INFO`: `ANDROID_FLASH_INFO_AVAILABLE update failed(%d)` dan `ANDROID_FLASH_INFO_CHARGE_DURATION update failed(%d)`.
  - Simbol internal yang ada:
    - `ExynosCameraActivityFlash::setTorchPower(uint)` (`0x1779e0`, **8 B**)
    - `ExynosCameraConfigurations::checkAdjustTorchPower(ExynosCameraActivityFlash*, flash_mode)` (`0x29df94`, 148 B)
    - `ExynosCameraMetadataConverter::translateFlashControlData` (`0x1a217c`, 824 B)
    - `ExynosCameraMetadataConverter::translateFlashMetaData` (`0x1a4fe0`, 760 B)
- Analisis biner `work/bug4_tele_eis/camera.exynos2100.so` (47.312 B):
  - Memuat path `/sys/class/camera/flash/rear_flash` (+ `rear_flash2`, `rear_flash3`, `front_flash`).
  - Simbol: `control_torch_flash` (`0x61bc`, 504 B), `set_torch_mode_common_internal`, `m_torchModeStatusChangeCB`.
  - Catatan penting: Karena `libexynoscamera3.so` tidak mengekspor `strengthMaximumLevel > 1`, CameraService/framework memakai default `1` (on/off biner).

### C. SystemUI Quick Settings Flashlight Slider — SIAP, MENTOK DI HAL
Sumber: qs_vs_cam_flash.txt, _details.txt (`sysui.zip`, 9 dex):
- SystemUI ColorOS **sudah mendukung penuh** API Torch Strength Android 13+:
  - `turnOnTorchWithStrengthLevel` (`classes7.dex`)
  - `getTorchStrengthLevel` (`classes.dex`)
  - `onTorchStrengthLevelChanged` (`classes.dex`, `classes2.dex`)
  - `FLASH_INFO_STRENGTH_MAXIMUM_LEVEL` (`classes.dex`, `classes2.dex`)
  - `FLASH_INFO_STRENGTH_DEFAULT_LEVEL` (`classes.dex`)
  - `FlashlightTorchValueObserver` (`classes4.dex`) & `torchStrengthUIDefaultLevel` (`classes2.dex`)
- Settings/prop terkait: `system:oplus.camera.flash=0`, `system:oplus.camera.torch=0`, `secure:flashlight_available=1`, `secure:flashlight_enabled=0`, `ro.oplus.system.camera.flashlight=com.oplus.motor.flashlight`.
- **Kesimpulan SystemUI:** Slider brightness flashlight QS mentok 1 step murni karena Camera2 HAL melaporkan `strengthMaximumLevel = 1` & `torchStrengthMaxLevel = 1`.

### D. OplusCamera UI & Feature Flag — BOTTLENECK #2 (TIDAK PAKAI API CAMERA2 STRENGTH)
Sumber: config_flash.txt, apk_flash_findings.txt, _details.txt:
- **Config aktif (`odm` & `donor` identik):**
  - `camera_unit_config`: `video_mode_featureTable.rear_main.flash/[off,torch]`, `parameter_feature_mapping.com.oplus.preview.flash.mode = ["flash", "String", "1"]`. **0 hit** untuk `three.flash`, `single.flash`, `softlight`, `flash.brightness`, `torch.level`, `torch_strength`, `flash_strength`.
  - `camera_unit_feature_config.protobuf`: hanya `com.oplus.preview.flash.mode`, `key_active_flash_mode`, `[off,torch]`, `pref_camera_videoflashmode_key`, `pref_camera_torch_mode_key`, `key_torch_soft_light_state`. **0 hit** untuk strength/brightness.
  - `oplus_camera_config`: terenkripsi/terkompresi (0 plaintext hit).
- **Kode APK (`OplusCamera_active.apk`, 31 dex + `jadx_dex1`/`jadx_dex12`):**
  - **0 hit** untuk API standar Camera2 torch strength (`turnOnTorchWithStrengthLevel`, `getTorchStrengthLevel`, `FLASH_INFO_STRENGTH_MAXIMUM_LEVEL`).
  - **Memiliki UI slider proprietary bawaan:** `com.oplus.camera.feature.basic.flash.ui.FlashBrightnessBar`, dikunci oleh feature flag:
    - `com.oplus.feature.single.flash.enable` (memanggil `r3()` di `FlashPresenter`/`i0.java`)
    - `com.oplus.feature.three.flash.enable` (memanggil `s3()` di `i0.java`)
    - `com.oplus.feature.torch.softlight.support` (khusus kamera depan)
  - Menyimpan nilai ke `pref_camera_video_flash_brightness_key` (`b9.a.v`), `pref_camera_capture_flash_brightness_key` (`b9.a.u`).
  - Mengirim parameter proprietary `CameraParameter.FLASH_BRIGHTNESS_LEVEL = "com.oplus.flash.brightness.level"` (`PreviewKey<int[]>` di `CameraParameter.java:823`).
- **Kesimpulan OplusCamera:** Ada dua gap sekaligus:
  1. Feature flag `single.flash.enable` / `three.flash.enable` tidak aktif di config sehingga `FlashBrightnessBar` tidak tampil di mode video.
  2. Kalaupun diaktifkan, OplusCamera mengirim vendor key `com.oplus.flash.brightness.level` (bukan API Camera2 `turnOnTorchWithStrengthLevel`), yang **tidak dipahami** oleh `libexynoscamera3.so` Exynos.

## 3. Klasifikasi Potensi Fix

| Komponen | Root Cause | Potensi Fix | Kompleksitas & Risiko |
| --- | --- | --- | --- |
| **Hardware / Kernel (`s2mpb02-led`)** | Tidak bermasalah (`max_brightness=15`) | Siap dipakai langsung | Rendah (validasi live write di Fase 2) |
| **QS Flashlight Slider (SystemUI)** | `libexynoscamera3.so` + `camera.exynos2100.so` tidak mengekspor `strengthMaximumLevel > 1` dan `turnOnTorchWithStrengthLevel` | **Fixable via HAL Patch** atau **Standalone Sysfs Tile/Overlay** | Tinggi jika patch provider/HAL (`MOD60` sudah mount `libexynoscamera3.so`); **Rendah** jika pakai wrapper sysfs |
| **Video Flash Brightness di OplusCamera** | (1) `single/three.flash.enable` off di config; (2) OplusCamera memakai `com.oplus.flash.brightness.level`, bukan Camera2 torch strength | **Partial / Fixable via Companion Sysfs App** (kontrol real-time `rear_flash` 1..15 saat rekam video) atau **Config + HAL/Bridge** (jauh lebih kompleks) | **Rendah & Paling Aman** lewat companion app/QS tile root menulis `/sys/class/camera/flash/rear_flash` (`1..15`); Tinggi jika patch `libexynoscamera3.so` + config `MOD60` + APK |

## 4. Rencana Fase 2 (Aman & Reversibel, Tanpa Merusak `MOD60=5` dan `AUDIO=3`)
1. **Prasyarat:** Hubungkan kembali `<DEVICE_SERIAL>` ke USB, selesaikan dump `props_settings_flash.txt`, dan verifikasi ulang `mountinfo` (`MOD60=5`, `AUDIO=3`).
2. **Validasi Kernel Sysfs Live-Test (Non-Destruktif, Reversibel):**
   - Uji apakah menulis nilai rendah ke `/sys/class/camera/flash/rear_flash` (mis. `1`, `5`, `10`, `15`, lalu kembalikan ke `0`) **atau** `/sys/class/leds/torch-sec1/brightness` benar-benar mengubah kecerahan fisik LED S21+ (dan cek apakah `rear_flash` memakai skala `1..15` atau kode Samsung `1001..1010`).
   - Uji perilaku **saat OplusCamera membuka preview/video dengan flash=`torch`**: apakah HAL menimpa ulang `rear_flash` setiap frame atau nilai sysfs tetap bertahan selama rekaman.
3. **Jalur Solusi Bertingkat (tanpa menyentuh `MOD60=5` & `AUDIO=3`):**
   - **Opsi A (Paling aman & cepat — disarankan untuk tahap awal):** Jika nilai `rear_flash` bertahan saat kamera aktif, buat modul KernelSU terpisah / companion controller (QS tile atau floating slider ringan untuk root) yang mengatur `/sys/class/camera/flash/rear_flash` (`1..15`) secara langsung, **0 sentuhan** ke `libexynoscamera3.so`, `OplusCamera_patched.apk`, maupun config `MOD60=5`.
   - **Opsi B (Native QS Flashlight Slider — riset lanjut terpisah):** Disassembly `control_torch_flash` (`camera.exynos2100.so:0x61bc`) dan cek apakah `vendor.samsung.hardware.camera.provider@4.0` mendukung HIDL/AIDL `turnOnTorchWithStrengthLevel` (jika provider hanya ICameraDevice@3.5/2.6 tanpa API strength, QS slider native tidak bisa hanya dengan patch `libexynoscamera3.so` — harus upgrade/shim provider).
   - **Opsi C (OplusCamera Native `FlashBrightnessBar` — kompleksitas tinggi):** Membutuhkan patch config di atas baseline `MOD60=5` (`com.oplus.feature.single.flash.enable`) **plus** bridge yang menerjemahkan `com.oplus.flash.brightness.level` ke `rear_flash` sysfs — tidak disarankan sebelum Opsi A tervalidasi.
