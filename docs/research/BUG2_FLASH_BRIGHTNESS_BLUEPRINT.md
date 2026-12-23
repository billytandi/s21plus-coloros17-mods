# Blueprint Fase 2 — Bug 2: Kontrol Level Brightness Flash Video (Torch Brightness Control)

> **Catatan publikasi:** Dokumen riset asli dari workspace lab; penyebutan path `work/...` merujuk arsip dump lokal yang tidak dipublikasikan. Biner OEM (`.apk`/`.so`) tidak didistribusikan.

**Device:** Samsung Galaxy S21+ 5G (`SM-G996B` / `t2s`, Exynos 2100, ADB `<DEVICE_SERIAL>`)
**ROM & Root:** ColorOS 17.0.1 (Android 17) + KernelSU Next (`su -mm`)
**Status Fase 1:** Read-only audit selesai (dari artefak lokal `work/bug2_flash_level/`; ADB sedang offline saat sesi audit).
**Estimasi Status Akhir:** `PARTIAL_WORKAROUND` (untuk UI slider native OplusCamera butuh bridge config/flag + HAL/sysfs; untuk QS Flashlight butuh HAL patch / `turnOnTorchWithStrengthLevel`; hardware sendiri 100% mampu 15 step).

---

## 1. Ringkasan Bukti Lapis demi Lapis

| Lapisan | Bukti Konkret | Status |
|---|---|---|
| **Hardware & Kernel (`s2mpb02-led`)** | `dmesg`: `[LED] s2mpb02_show , MAX STEP TORCH_LED:15` (5 hit). `/sys/class/leds/torch-sec1/max_brightness = 15`, `/sys/class/leds/leds-sec1/max_brightness = 15` (`0644 root:root`). `/sys/class/camera/flash/rear_flash` (`0660 cameraserver:system`, `u:object_r:sysfs_camera_writable:s0`). | **READY (15 step)** |
| **Camera HAL (`camera.exynos2100.so` + `libexynoscamera3.so`)** | `dumpsys media.camera` ID 0: `available=TRUE`, tetapi `strengthMaximumLevel (50002)=1`, `strengthDefaultLevel (50003)=1`, `singleStrengthMaxLevel (40007)=1`, `torchStrengthMaxLevel (40009)=1`. `camera.exynos2100.so` (47 KB) punya `control_torch_flash` → tulis `/sys/class/camera/flash/rear_flash` (`1001/1002/1004/1006/1009`), belum expose multi-level Camera2. `libexynoscamera3.so` (3.51 MB, bind-mount modul 60fps) punya `setTorchPower(uint)` & `checkAdjustTorchPower`, tapi tidak mem-publish `strengthMaximumLevel > 1` atau membaca `ANDROID_FLASH_STRENGTH_LEVEL` (`0x40006`). | **GAP UTAMA (HAL Clamp = 1)** |
| **SystemUI / QS Flashlight ColorOS** | Sudah memakai Camera2 API Android 13+: `turnOnTorchWithStrengthLevel`, `getTorchStrengthLevel`, `FLASH_INFO_STRENGTH_MAXIMUM_LEVEL`, `FlashlightTorchValueObserver`. Mentok 1 step karena HAL melapor `1`. | **READY (menunggu HAL > 1)** |
| **OplusCamera APK & Config (`odm` / `donor`)** | Config aktif (`camera_unit_config`, `camera_unit_feature_config.protobuf`) hanya mendefinisikan `com.oplus.preview.flash.mode = [off, torch]` dan `flash = [on, off, auto, torch]`. **0 string** API Camera2 `turnOnTorchWithStrengthLevel` / `FLASH_INFO_STRENGTH` di 30 dex. Namun APK **sudah punya** UI & key proprietary: `FlashBrightnessBar`, `pref_camera_video_flash_brightness_key`, `CameraParameter.FLASH_BRIGHTNESS_LEVEL` (`com.oplus.flash.brightness.level`), digerbang flag `com.oplus.feature.three.flash.enable` / `com.oplus.feature.single.flash.enable`. | **GAP KEDUA (Flag off + Vendor Key tidak dikonsumsi HAL)** |

---

## 2. Mengapa Tidak Muncul di S21+ Ini (Root Cause Ganda)

1. **Di Quick Settings ColorOS:** SystemUI membaca `android.flash.info.strengthMaximumLevel (50002)` dari Camera HAL. Karena `libexynoscamera3.so` / `camera.exynos2100.so` mengembalikan `1`, UI slider dianggap tidak tersedia (hanya on/off).
2. **Di OplusCamera (mode Video):** Aplikasi tidak memakai Camera2 `turnOnTorchWithStrengthLevel`, melainkan vendor preview key `com.oplus.flash.brightness.level` yang di-gate oleh `com.oplus.feature.three.flash.enable` / `com.oplus.feature.single.flash.enable` (saat ini mati/tidak ada di config `odm`/`donor`). Walaupun UI `FlashBrightnessBar` dipaksa muncul lewat config, Exynos HAL tidak mengenali key `com.oplus.flash.brightness.level`, sehingga nilai slider tidak akan mengubah arus LED `s2mpb02`.

---

## 3. Opsi Rancangan Patch Non-Destruktif (Fase 2)

> **Guardrail:** Jangan modifikasi permanen `/vendor`, `/odm`, `/system`, `/product`. Jangan timpa `OplusCamera_patched.apk` (milik `coloros_camera_audio_fix` v1.1). Jangan sentuh folder proyek pribadi/cadangan user. Uji live dulu via `su -mm -c "mount --bind ..."`, baru kemas ke modul KernelSU baru (`/data/adb/modules/coloros_flash_level_fix/`).

### Opsi A — **Paling Aman & Cepat (Recommended Fallback / Workaround Nyata)**
**Pendekatan:** Kontrol level brightness langsung ke node kernel `s2mpb02` (`/sys/class/camera/flash/rear_flash` atau `/sys/class/leds/torch-sec1/brightness`, step `1..15`) lewat utilitas/QS tile/helper root ringan (tanpa menyentuh `libexynoscamera3.so` atau `OplusCamera_patched.apk`).
- **Kelebihan:** Risiko regresi 0% terhadap Audio Fix v1.1, modul 60fps, dan stability kamera. Terbukti kompatibel karena `dmesg` mengonfirmasi `MAX STEP TORCH_LED:15`.
- **Kekurangan:** Bukan slider native di dalam UI video OplusCamera.

### Opsi B — **Bridge Native untuk QS Flashlight (Camera2 HAL `setTorchStrengthLevel`)**
**Pendekatan:** Patch/shim minimal pada `camera.exynos2100.so` (belum di-bind-mount modul mana pun!) agar:
1. Melaporkan `strengthMaximumLevel (50002)` dan `torchStrengthMaxLevel (40009)` = `5` (memetakan ke nilai Samsung `rear_flash` `1001/1002/1004/1006/1009` yang sudah ada di binary!).
2. Mengimplementasikan `turn_on_torch_with_strength_level(id, level)` → `control_torch_flash(REAR, true, mapped_level)`.
- **Syarat Fase 2:** Verifikasi dulu apakah `cameraserver` + `camera.provider@2.7-service` mendukung `turnOnTorchWithStrengthLevel` pada `camera.exynos2100.so` (legacy HAL wrapper).
- **Risiko:** Sedang (berpotensi restart `camera.provider` jika signature/struct salah; wajib backup & live-test via `su -mm`).

### Opsi C — **Native Slider OplusCamera Video Flash (`FlashBrightnessBar`)**
**Pendekatan:** Kombinasi 2 lapis:
1. Aktifkan `com.oplus.feature.three.flash.enable` (atau `single.flash.enable`) di overlay config (harus hati-hati karena `camera_unit_config` & `camera_unit_feature_config.protobuf` sedang di-bind-mount oleh `coloros_camera_60fps_fix` — **jangan tabrak mount-stack**).
2. Tambahkan listener/hook kecil (atau bridge di HAL/shim) yang menerjemahkan `com.oplus.flash.brightness.level` → `setTorchPower` / `/sys/class/camera/flash/rear_flash`.
- **Risiko:** Tinggi & kompleks (config `oplus_camera_config` terenkripsi/terkompresi, `libexynoscamera3.so` 3.51 MB sudah di-patch modul 60fps). Tidak disarankan sebelum Opsi B terbukti jalan.

---

## 4. Rencana Eksekusi Fase 2 (Urutan Aman)

1. **Verifikasi Koneksi & Baseline Live (saat ADB `<DEVICE_SERIAL>` terhubung):**
   - Cek `mountinfo` (`MOD60=5`, `AUDIO=3`), izin `/sys/class/camera/flash/rear_flash`, dan uji tulis singkat nilai rendah→tinggi→0 (`0` = off) untuk memetakan nilai `1001/1002/1004/1006/1009` vs `1..15` pada `rear_flash`.
   - Rekam baseline `dmesg` & `logcat` (pastikan tidak ada thermal/current error).
2. **Evaluasi `camera.exynos2100.so` (disassembly kecil `control_torch_flash`):**
   - Konfirmasi apakah HAL legacyExynos memetakan `1001..1009` → step 1..5 dan apakah `camera.provider` memiliki simbol `turnOnTorchWithStrengthLevel`.
3. **Implementasi & Live-Test Opsi B (jika feasible) atau Opsi A:**
   - Mount eksperimen via `su -mm -c "mount --bind ..."`, cek `/proc/self/mountinfo` (anti mount-stack).
   - Uji: buka OplusCamera, nyalakan flash video, ubah level, cek `flash_state` / `rear_flash`, pastikan kamera tidak FC dan audio rekaman 48 kHz stereo tetap normal.
4. **Rollback Instan (jika gagal / 3× percobaan berturut-turut gagal):**
   - `su -mm -c "umount /vendor/lib64/hw/camera.exynos2100.so"` (atau path target bind-mount eksperimen)
   - `su -mm -c "echo 0 > /sys/class/camera/flash/rear_flash"`
   - Disable/hapus `/data/adb/modules/coloros_flash_level_fix/` lalu `killall -9 android.hardware.camera.provider@2.7-service` (hanya jika sempat di-mount) atau reboot.
   - Verifikasi `MOD60=5` dan `AUDIO=3` tetap utuh.
