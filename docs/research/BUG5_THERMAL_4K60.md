# Bug 5 — Blueprint Fase 2 (Tuning Aman & Non-Destruktif 4K60 + Flash)

> **Catatan publikasi:** Dokumen riset asli dari workspace lab; penyebutan path `work/...` merujuk arsip dump lokal yang tidak dipublikasikan. Biner OEM (`.apk`/`.so`) tidak didistribusikan.

**Tanggal:** 20 Desember 2026  
**Target:** Samsung Galaxy S21+ 5G (`SM-G996B` / `t2s`, Exynos 2100, ColorOS 17.0.1, `5.4.302-Floppy-v1.1.2-KN`)  
**Status Audit Fase 1:** Selesai (strict read-only pada 29 artefak lokal di `work/bug5_thermal_4k60/`; ADB `<DEVICE_SERIAL>` sedang tidak tersambung sehingga telemetri *live* saat rekam 4K60 + flash menunggu Fase 2A).

---

## 1. Ringkasan Temuan & Root Cause

| Prioritas | Faktor | Bukti Konkret | Status Kepastian |
|---|---|---|---|
| **P1 (Utama)** | **`sched_util_clamp_min=1024` & `devfreq_mif` MAX saat idle** | `/proc/sys/kernel/sched_util_clamp_min=1024`, `sched_util_clamp_min_rt_default=1024`, `sched_util_clamp_max=1024` (`pmqos_uclamp_devfreq.txt`). `policy7` (X1) berada di **`2912000 kHz` (MAX) selama 86,5% waktu aktif** (42,1% total / `47005.0s`); `policy0` di `2210000 kHz` 49,6% aktif (`local_analysis.txt`). `17000010.devfreq_mif` berada di `3172000` (MAX, min `546000`) saat idle. | **Terkonfirmasi** (penyebab/pemilik tulis `1024` masih perlu dicek saat ADB tersambung) |
| **P2 (Sekunder)** | **LED Torch preset di step maksimum (`15/15`) tanpa kontrol brightness (Bug 2)** | `dmesg_thermal.txt`: `[LED] s2mpb02_show , MAX STEP TORCH_LED:15`; `rear_flash=15` (`flash_state=0`); `/sys/class/leds/torch-sec1` hanya punya `brightness`/`max_brightness=15` tanpa node `current`/`duty`. `ro.oplus.system.camera.flashlight=[com.oplus.motor.flashlight]` (sisa port OP13). | **Terkonfirmasi** pada preset node; delta arus mA & suhu per step menunggu uji *live* |
| **P3 (Mismatch Port)** | **`horae` & `sys_thermal_config.xml` sisa Qualcomm/OP13** | `horae` (`BCOMPILE_PLATFORM:qssi`, `horae.conf` biner/terenkripsi, tanpa config Exynos) gagal buka `/proc/shell-temp` tiap 5s, fallback ke `thermal_zone8` (battery) dengan AVC denied. `HoraeHelper` lapor `thermalStatus:5` sementara `dumpsys_thermalservice.txt` = `0`. `sys_thermal_config.xml` menunjuk `thermal_zone84` (tidak ada di Exynos 2100 yang hanya punya `thermal_zone0..8`). `horae` riwayat puncak `47.3°C` (`shelltemp max=47.6°C`). | **Terkonfirmasi** mismatch config; aksi FPS drop/torch-off di suhu ≥40°C belum terekam |
| **P4 (Codec/Profil)** | **Default `H264` & `media_profiles` tanpa profil 4K60/HEVC** | `pref_video_codec_key='H264'`; `device_media_profiles_V1_0.xml` hanya punya `h264 3840x2160@30fps 48 Mbps`. HW encoder `c2.exynos.h264.encoder` & `c2.exynos.hevc.encoder` (perf point `3840x2160=120`) tersedia berdampingan dengan `c2.android.*` (SW). | **Perlu verifikasi *live*** encoder & bitrate aktual saat rekam 4K60 |

**Proteksi Kernel (JANGAN DIMATIKAN):**  
Trip points `step_wise` kernel Exynos: `BIG/MID` passive `85°C` (`active 65°C`, `hot 120°C`), `G3D` passive `88°C`, `ISP` active `95–115°C`, `hot 120°C`. Baterai `sec_bat_thermal_check`: warm `42.0°C`, overheat `50.0°C`.

---

## 2. Rencana Fase 2 (Bertahap & Non-Destruktif)

### Fase 2A — Validasi Read-Only Saat ADB `<DEVICE_SERIAL>` Tersambung (Wajib Sebelum Tuning)
1. Cari pemilik penulisan `sched_util_clamp_min=1024` & `devfreq_mif=3172000` (cek `init*.rc`, script KernelSU, `perfservice`, `gpu_boost`).
2. Ambil telemetri *live* baseline saat rekam 4K60 (uji 1: flash OFF, uji 2: flash ON) per detik selama ±3–5 menit atau sampai framedrop/torch mati:
   - `thermal_zone0..8/temp`, `cooling_device0..5/cur_state`
   - `policy0/4/7 scaling_cur_freq`, `devfreq_mif/mfc/mfc1/isp cur_freq`, GPU freq
   - `bat_temp`, `chg_temp`, `bat_current_now`
3. Ambil `logcat` terfilter (`OplusCamera`, `HoraeHelper`, `CCodec`, `MediaCodec`, `Thermal`) + `ffprobe` hasil video (codec aktual, bitrate, fps aktual) untuk memastikan:
   - Apakah encoder benar-benar `c2.exynos.*` atau jatuh ke `c2.android.*`.
   - Apakah `thermalStatus:5` di `HoraeHelper` memicu drop FPS/tutup flash atau hanya enum berbeda.
4. Uji aman delta arus baterai torch step `15` vs step menengah (mis. `6`–`8`) menggunakan `torch-sec1/brightness` (hanya sementara, kembalikan ke semula).

### Fase 2B — Kandidat Tuning Aman (Uji Satu Per Satu, Bukan Sekaligus)
1. **Tuning P1 — Normalisasi `sched_util_clamp_min` (Dampak Terbesar & Paling Aman):**
   - **Target:** `/proc/sys/kernel/sched_util_clamp_min` & `/proc/sys/kernel/sched_util_clamp_min_rt_default`.
   - **Perubahan konseptual:** Uji runtime sementara dari `1024` → `0` (standar Linux/Android untuk mengizinkan `schedutil` turun frekuensi saat beban ringan/sedang; `sched_util_clamp_max` tetap `1024`).
   - **Verifikasi objektif:** Idle `policy7` turun ke `160–800 MHz` (bukan stuck `2912 MHz`), `time_in_state` lebih sehat, suhu idle & 4K60 turun, FPS 4K60 tetap stabil (tidak *stutter*).
   - **Rollback:**
     ```sh
     su -c "echo 1024 > /proc/sys/kernel/sched_util_clamp_min"
     su -c "echo 1024 > /proc/sys/kernel/sched_util_clamp_min_rt_default"
     ```
2. **Tuning P2 — Validasi & Pengurangan Panas Torch (`rear_flash` / Bug 2):**
   - **Target:** `/sys/class/camera/flash/rear_flash` (nilai saat ini `15`, max `15`).
   - **Perubahan konseptual:** Setelah uji delta arus/terang di Fase 2A, jika step `15/15` terbukti menyumbang panas besar, uji batas aman sementara (mis. step `8`–`10`) dan sinkronkan dengan investigasi Bug 2 (slider brightness video).
   - **Rollback:**
     ```sh
     su -c "echo 15 > /sys/class/camera/flash/rear_flash"
     ```
3. **Tuning P3 — Perbaikan `sys_thermal_config.xml` (Opsional & Hati-Hati, Hanya Jika Terbukti Menjadi Pemicu):**
   - **Target:** `/my_stock/etc/ThermalServiceConfig/sys_thermal_config.xml` (via bind-mount KernelSU `su -mm`, JANGAN ubah partisi langsung).
   - **Perubahan konseptual:** Perbaiki `thermal_heat_path` dari `/sys/class/thermal/thermal_zone84/temp` (tidak ada) ke zone baterai/skin Exynos yang valid (`thermal_zone8` setelah dikonfirmasi di Fase 2A), **TANPA** mematikan `horae` atau menaikkan threshold melebihi batas aman baterai (`42°C` warm / `50°C` overheat).
   - **Catatan:** Jangan mengedit/meng-override `horae.conf` biner kecuali formatnya sudah dipahami penuh.
   - **Rollback:** `su -mm -c "umount /my_stock/etc/ThermalServiceConfig/sys_thermal_config.xml"` lalu disable modul eksperimen jika sudah dikemas.
4. **Tuning P4 — Codec HEVC (`H265`) di OplusCamera (Tanpa Ubah File Sistem):**
   - **Perubahan konseptual:** Bandingkan suhu, arus baterai, `mfc` load, dan FPS aktual saat rekam 4K60 menggunakan `H264` (default saat ini) vs `H265` (HEVC) via pengaturan kamera.
   - **Tujuan:** Jika `H265` memakai `c2.exynos.hevc.encoder` lebih efisien, gunakan sebagai rekomendasi baseline atau uji penyesuaian `device_media_profiles_V1_0.xml` (via bind-mount reversibel) hanya jika diperlukan.

---

## 3. Aturan Keamanan Thermal & Kriteria Berhenti
- **DILARANG** mematikan/menaikkan trip point kernel (`thermal_zone*/trip_point_*`, `step_wise` 85/88/95/120°C) atau batas suhu baterai `sec_bat_thermal_check` (warm `42°C`, overheat `50°C`).
- **DILARANG** menonaktifkan `thermalservice` atau `horae` secara permanen tanpa bukti bahwa keduanya penyebab utama; utamakan memperbaiki akar boros daya (`sched_util_clamp_min=1024`, `devfreq_mif`, torch `15/15`).
- **Stop & Rollback otomatis** pada uji *live* jika:
  - Suhu baterai menyentuh `≥ 45°C` atau `BIG/GPU/AP` menyentuh `≥ 90°C` berkelanjutan.
  - Kamera FC, `cameraserver` / `audioserver` restart loop, atau muncul audio defect (melanggar Audio Fix v1.1).
  - `MOD60=5` dan `AUDIO=3` pada `/proc/self/mountinfo` terganggu.
- **Target kelulusan Fase 2:** Rekam 4K60 + flash minimal **5–10 menit** stabil tanpa framedrop ekstrem, shutdown kamera, atau suhu berbahaya, serta audio video 48 kHz stereo tetap utuh.
