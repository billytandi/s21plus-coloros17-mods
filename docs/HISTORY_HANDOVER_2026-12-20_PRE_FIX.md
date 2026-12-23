# Handover Teknis — Modding Kamera, Audio & Port ColorOS 17.0.1 (Galaxy S21+ 5G Exynos)

**Tanggal Update:** 20 Desember 2026 (WIB)  
**Mode Kerja:** Handover untuk orkestrasi multi-agent (target *orchestrator* Neon via MCP + *worker* teknis)  
**Status Baseline:** Audio rekaman video (`coloros_camera_audio_fix` v1.1) dan *unlock* 60fps/0.5x (`coloros_camera_60fps_fix` v1.1) aktif via KernelSU Next, namun **5 regresi/kekurangan lapangan baru** masuk ke antrean prioritas.

---

## 1. Lingkungan Perangkat & Aturan Eksekusi

* **Perangkat:** Samsung Galaxy S21+ 5G (`SM-G996B` / `t2s`, Exynos 2100, ADB serial `<DEVICE_SERIAL>`)
* **OS & Root:** Port ColorOS 17.0.1 (Android 17) + FlopKernel, root via KernelSU Next (`su -mm` untuk *global mount namespace*)
* **Trigger Boot:** `/odm/etc/init/zz_camera_audio_fix.rc` → `/data/adb/coloros_camera_audio_fix/boot_apply.sh` (`sleep 6` → `/data/adb/ksud post-fs-data`)
* **Modul Aktif:**
  * `/data/adb/modules/coloros_camera_audio_fix/` (v1.1)
  * `/data/adb/modules/coloros_camera_60fps_fix/` (v1.1) + backup di `/sdcard/Documents/backup/coloros_camera_60fps_fix/`
* **Larangan Keras:** Jangan memodifikasi permanen `/vendor`, `/odm`, `/system`, `/product`; jangan menyentuh folder cadangan/proyek pribadi (tidak dipublikasikan).

---

## 2. Temuan Lapangan Terbaru (Prioritas Perbaikan)

1. **Type-C AUX tidak keluar ke audio mobil (tetap ke speaker/HP):**
   * *Hipotesis awal:* *Routing* USB audio / *audio policy* port ColorOS 17 tidak memetakan *accessory* Type-C analog/dongle ke *sink* aktif, atau restart `vendor.audio-hal` / `audioserver` di modul audio memengaruhi *state* *device* USB.
   * *Bukti yang perlu diambil:* `dumpsys audio` saat colok Type-C AUX, `logcat` terkait `UsbDeviceManager` / `audio_hw_primary`, dan cek apakah *audio policy* lama sempat tersentuh.
2. **Flash video tidak punya kontrol level brightness:**
   * *Hipotesis awal:* Fitur *torch/flash level* di OplusCamera bergantung pada *feature flag* / *vendor tag* / UI *slider* yang tidak tersedia atau tersembunyi di konfigurasi port.
   * *Bukti yang perlu diambil:* `camera_unit_config` & `camera_unit_feature_config.protobuf` untuk `flash/` + sysfs LED torch di `/sys/class/leds/`.
3. **Kurva volume tidak linear (100% keras, turun sedikit langsung kecil):**
   * *Hipotesis awal:* *Volume curve* / *DRC* / *gain table* di *audio policy* atau HAL Exynos tidak cocok dengan *profile* ColorOS 17.
   * *Bukti yang perlu diambil:* `dumpsys audio` (kurva `STREAM_MUSIC` / `STREAM_RING`) dan perbandingan `audio_policy_configuration*.xml`.
4. **Lensa TELEPHOTO belum ada & hasil rekam geter parah saat lari (di OneUI stabil):**
   * *Hipotesis awal:* Sensor telefoto belum terekspos/ter-route penuh ke *camera provider* / konfigurasi OplusCamera; getaran saat lari menandakan EIS/VDIS/OIS *fusion* belum aktif optimal di *mode* & resolusi yang dipakai.
   * *Bukti yang perlu diambil:* `dumpsys media.camera` (daftar ID & *stabilization modes*), log `FrameFactory` / EIS saat rekam 1x/0.5x sambil gerak.
5. **Rekam 4K60 + flash ±3 menit langsung panas & *framedrop* (di OneUI 4K60 1 jam aman):**
   * *Hipotesis awal:* *Thermal mitigation* / *skin temp limit* / *camera FPS drop* di port ColorOS atau *current limit* PMIC saat LED flash + *encoder* 4K60 jalan bersamaan memicu *throttling* agresif.
   * *Bukti yang perlu diambil:* `dumpsys thermalservice`, `/sys/class/thermal/thermal_zone*/temp`, `logcat` saat *framedrop* terjadi.

---

## 3. Rencana Orkestrasi Otonom (Neon → Worker via MCP)

* **Peran Orchestrator (Neon):** Memecah 5 item di atas menjadi *thread* terpisah di T3 Code, menetapkan *acceptance criteria* per item, mereview hasil *worker*, dan memutuskan *go/no-go* rollback.
* **Pembagian Worker (Paralel / Terisolasi):**
  * *Worker Audio (AUX + Volume Curve):* Audit `dumpsys audio` & *policy* tanpa menyentuh `audio.primary.exynos2100.so` patch 60fps/rekaman kecuali terbukti sumbernya.
  * *Worker Camera HAL/EIS & Telefoto:* Audit `dumpsys media.camera`, *sensor mode*, dan *EIS/OIS bridge*.
  * *Worker Thermal & Flash:* Audit `thermalservice`, *torch sysfs*, *battery/PMIC current*, dan *config* `flash/`.
* **Kontrak Eksekusi Aman:**
  * Fase 1 selalu **read-only dump** (tidak ada *write* ke modul).
  * Fase 2 **live bind-mount eksperimen** + uji singkat, catat metrik.
  * **Stop & rollback otomatis** jika muncul *bootloop*, *audioserver/camera provider restart loop*, atau audio mati total.

---

## 4. Checklist Verifikasi Cepat (Pasca-Perubahan)

* [ ] `MOD60=5` dan `AUDIO=3` pada `/proc/self/mountinfo` (tanpa `(deleted)` di `/proc/*/maps`)
* [ ] Type-C AUX memutar audio ke head unit mobil & *step* volume terasa proporsional
* [ ] Kontrol brightness flash muncul & berfungsi di mode video
* [ ] Lensa telefoto muncul & rekam gerak cepat (lari) lebih teredam dibanding baseline
* [ ] Uji 4K60 + flash minimal 5–10 menit tanpa *framedrop* ekstrem atau *shutdown* kamera