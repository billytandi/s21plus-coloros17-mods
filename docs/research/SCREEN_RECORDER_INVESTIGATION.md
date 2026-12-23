# Laporan Investigasi & Rekomendasi — Screen Recording Smoothness (ColorOS 17.0.1, SM-G996B / t2s)

> **Catatan publikasi:** Dokumen riset asli dari workspace lab; penyebutan path `work/...` merujuk arsip dump lokal yang tidak dipublikasikan. Biner OEM (`.apk`/`.so`) tidak didistribusikan.
Tanggal: 2026-12-22 (device <DEVICE_SERIAL>, Exynos 2100, KernelSU Next, SELinux Permissive)

## Ringkasan Eksekutif
- Tidak ada perubahan permanen. Baseline dikembalikan: `debug.sf.enable_hwc_vds=false`, `disable_window_blurs=null`, `min_refresh_rate=null`, `peak_refresh_rate=120.00001`, `gpu_min_clock=130000`. Semua mount eksperimen sudah bersih (0 mount).
- Hardware VDS (`debug.sf.enable_hwc_vds=true` -> Exynos repeater/HWC) **tidak bisa dipakai di port ini**: kernel driver + label SELinux + ueventd ada, tetapi daemon userspace Samsung (`remotedisplay`/WFD) yang membuka `/dev/repeater`, MAP 3 dma-buf, dan START context **tidak terpasang** di ColorOS. Tidak ada satu pun ELF/APK di perangkat yang mereferensikan `/dev/repeater`.
- Dengan `enable_hwc_vds=false`, SurfaceFlinger mengomposisi virtual display lewat GPU (RenderEngine Ganesh / Mali-G78). Real ColorOS Screen Recorder berjalan ~60 fps VFR (1080x2400 H.264 ~12–13.5 Mbps, median 16.0 ms, p95 ~18 ms) tetapi pada scroll penuh Settings **15–18% frame identik berulang** (konten unik efektif ~49–51 fps dari container 60 fps).
- Ini **bukan** GPU overload: `GPU missed frame count` tetap 0 dan `Total missed` hanya +7..+13 selama 4 s; GPU busy rata-rata ~19% (puncak 62–67%) pada 276 MHz rata-rata (maks 676 MHz). Memaksa `gpu_min_clock=676000` tidak memperbaiki (duplikat justru 15.7% vs 6.5% di run yang sama — variasi run tinggi).
- Menonaktifkan blur (`disable_window_blurs=1`) benar menghapus `blurRegions` di SF, tetapi Settings tidak punya layer blur; rasio frame berulang 16.7% (blur off) vs 15–18.3% (blur on) — tidak ada perbaikan berarti.
- Kunci 60 Hz via `min_refresh_rate`/`peak_refresh_rate=60.000004` **tidak berlaku untuk Settings**: ColorOS (`oplus_customize_screen_refresh_rate`, `oplus_refreshrate_override`) memaksa mode aktif kembali ke 120 Hz begitu Settings diluncurkan. Ini menjelaskan hasil tes "60Hz lock" sebelumnya (tetap ~104 fps dan lonjakan Total missed +276).
- Rekomendasi: pertahankan `debug.sf.enable_hwc_vds=false`; jangan aktifkan HWC VDS tanpa mem-port client repeater. Perbaikan tuntas membutuhkan port daemon `remotedisplay`/userspace repeater client (risiko tinggi). Workaround praktis: perekam yang meminta virtual display 120 Hz (AOSP `screenrecord` menghasilkan ~107 fps, ~12.8% frame identik, konten unik jauh lebih banyak).

## A. Arsitektur Exynos VDS / Repeater & Kenapa Tidak Siap

### A1. Jalur kernel yang ada di device
- Modul: `repeater` (36864 B, refcnt 2, dipakai `exynos_mfc` + `dpu`), `tsmux` (81920 B, refcnt 1, `exynos_mfc`).
- Device node: `/dev/repeater` char 10:76, mode `crw-rw----`, owner `vendor_remotedisplay`, group `graphics`; label SELinux `repeater_device` (`/vendor/etc/selinux/vendor_file_contexts:988`); aturan ueventd ada di `/vendor/ueventd.rc:64` dan `/system/etc/ueventd.rc:200` (`0660 oem_5386 graphics`).
- Sumber upstream (FlopKernel-Series/flop_exynos2100_kernel) di `work/screenrecord/hwc/`:
  - `repeater_dev.c`: `static struct repeater_device *g_repeater_device` hanya di-set saat `repeater_open()` dan di-clear saat `repeater_release()`; `REPEATER_MAX_CONTEXTS_NUM=1`; status context: `REPEATER_CTX_INIT(0) -> MAP -> START -> PAUSE`.
  - `repeater_request_buffer(info, owner)` (`repeater_dev.c:42`): gagal jika `!g_repeater_device` (log `g_repeater %pK`) atau `ctx->ctx_status == REPEATER_CTX_INIT` (log `ctx_status %d`).
  - Userspace flow yang diharapkan: `open("/dev/repeater")` -> `REPEATER_IOCTL_MAP_BUF` (3 dma-buf, `repeater_dev.c:910`) -> `REPEATER_IOCTL_START` (ctx START) -> konsumen encode.
  - Caller `repeater_request_buffer`: `decon_core.c:4656` (ioctl `EXYNOS_SET_REPEATER_BUF` = `_IOW('F',615,bool)` = `0x40014667`, `decon_core.c:4634`) dan `mfc_core_otf.c:186` (`owner=1`). Decon memakai `repeater_get_valid_buffer`/`repeater_set_valid_buffer` untuk HWFC writeback (`decon_core.c:1650-` dan `:3068`) — jadi repeater adalah penyedia buffer HWFC/SBWC untuk writeback decon dan OTF MFC.
  - `libexynosdisplay.so` tidak berisi string `/dev/repeater`; ia hanya mengirim ioctl decon tersebut lewat `ExynosDisplayFbInterface::setRepeaterBuffer(bool)` (logcat `display : setRepeaterBuffer:: val(0/1)`).
- Virtual display userspace: `ExynosVirtualDisplay` punya mode WFD (`setWFDMode`/`getWFDMode`), `setVDSGlesFormat`, `setSecureVDSMode`, `setCompositionType` (memilih tipe komposisi 2/3), dan `ExynosVirtualDisplayFbInterface::init` membuka framebuffer WB. `libExynosHWCService.so` (dan service TW yang berjalan) mengekspos entry point WFD/virtual display, tetapi tidak ada yang membuka `/dev/repeater`.

### A2. Bukti client userspace tidak ada di ColorOS
- `grep -rl '/dev/repeater'` pada `/vendor /system_ext /odm /product /system/bin /system/lib64 /system/etc /apex`: **hanya** `/vendor/etc/selinux/vendor_file_contexts`, `/vendor/ueventd.rc`, `/system/etc/ueventd.rc`. Tidak ada binary/library/APK.
- Tidak ada binary `remotedisplay*` maupun init rc untuk itu; policy `remotedisplay` / `repeater_device` hanya warisan vendor sepolicy Samsung.
- Satu-satunya service WFD: Qualcomm `wfdservice`/`wfdservice64` (`/system_ext`, rc hanya start pada `vendor.wfdservice[64]=enable`, nonaktif, tanpa string repeater).
- Tidak ada proses yang memetakan/membuka `/dev/repeater` (`/proc/*/fd`, `/proc/*/maps` kosong).
- Uji langsung: membuka `/dev/repeater` dan menahan fd saat `enable_hwc_vds=true` hanya memindahkan error dari `repeater_request_buffer:55 g_repeater NULL` menjadi `repeater_request_buffer:71 ctx_status 0` + `Failed to get repeater_buf_info`; `screenrecord` menghasilkan file 0 byte. Artinya `g_repeater_device` saja tidak cukup — context harus MAP+START dengan 3 dma-buf valid dan konsumen MFC.
- Selinux Permissive (bukan penghalang); `libexynosdisplay` composer berjalan uid system/gid graphics.

### A3. Kesimpulan A
`debug.sf.enable_hwc_vds=true` di port ColorOS tidak mungkin berhasil tanpa menghadirkan userspace client Exynos repeater (`remotedisplay`) yang di OneUI ada di partisi system Samsung. Kernel dan vendor partition menyediakan driver/device/label, tetapi binary pendorongnya tidak ikut terpasang. Mengaktifkan prop ini hanya membuat virtual display gagal dibuat dan rekaman 0 byte.

## B. Bukti `enable_hwc_vds=false` Menyebabkan Frame Berulang di Settings

### B1. Pipeline saat VDS dimatikan
- RenderEngine SF: `RE GLES (Ganesh)` di Mali-G78, OpenGL ES 3.2, algoritma blur `KawaseDualFilterV2`. Semua komposisi virtual display (rekaman) jatuh ke GPU.
- ColorOS Screen Recorder (terverifikasi via QS tile & `am`/UI otomatis): `MediaProjection TYPE_SCREEN_CAPTURE` privileged, mirror display 5 -> display 0; virtual display `OPLUSScreenRecording` `uniqueId=virtual:com.oplus.screenrecorder,10240,OPLUSScreenRecording,0`, 1080x2400, `modeId 5`, **`renderFrameRate 60.0`**.
- Output encoder: H.264 1080x2400, VFR, bitrate ~12.0–13.7 Mbps, audio AAC; `nb_frames` 353–366 untuk durasi 5.7–6.0 s (avg 61.5–62.5 fps), median interval 16.0 ms, p95 17.6–18.1 ms, p99 ~19.3–20.0 ms, max 39.9–134 ms (1 frame).

### B2. Tes real ColorOS recorder (Settings, 8 swipe 120 ms, 3 run baseline + 2 run "60Hz")
| Run | Kondisi | Frames | Avg fps | delta med / p95 | frame identik (diff<0.1) detik scroll penuh |
|---|---|---|---|---|---|
| R1 | baseline (blur on) | 355 | 62.51 | 16.0 / 18.0 ms | 11/60 & 11/60 (18.3%) |
| R2 | `disable_window_blurs=1` | 357 | 62.31 | 16.0 / 18.1 ms | 10/60 & 10/60 (16.7%) |
| R3 | baseline + sampling mode | 366 | 61.47 | 16.0 / 17.7 ms | 9/60 & 9/60 (15.0%) |
| R4 | min/peak=60 (gagal, tetap 120Hz) | 353 | 62.19 | 16.0 / 17.6 ms | 9/60 & 9/60 (15.0%) |
| R5 | min/peak=60 (gagal, tetap 120Hz) | 354 | 61.60 | 16.0 / 17.7 ms | 15/60 & 7/60 (18.3%) |
- Metode: decode raw 108x240 gray (ffmpeg passthrough), MAD antar frame; "identik" = MAD < 0.1/255. Detik 2–3 adalah puncak swipe penuh. Detik statis (countdown 0 s & 5 s) tentu 100% frame sama sehingga rasio total file ~50%+ menyesatkan; angka adil adalah detik scroll penuh = 15–18%.
- Tidak ada perbaikan berarti dari blur off (16.7% vs 15–18.3%) — Settings tidak memakai layer blur. SF tetap menampilkan `Background Blurs Enabled (Kawase dual-filtering V2)`; layer launcher punya `blurRegions radius=200`, dan `disable_window_blurs=1` menghapus blurRegions itu secara live.

### B3. Tes AOSP screenrecord & counter SF (pembanding)
- Tanpa rekaman (Settings scroll 8 swipe, 9 s): Total missed +10, GPU missed +1; GPU avg 215 MHz/max 585, busy avg 16.3%/max 48%.
- Dengan AOSP screenrecord + scroll (4 s, test6 base3): 368 frames / 3.43 s (~107 fps), median delta 8.4 ms, p95 10.1 ms; Total missed +13, **GPU missed +0**; GPU avg 276 MHz/max 676, busy avg 18.8%/max 62%.
- Frame identik AOSP (diff<0.1): 47/367 = 12.8% (stream 120Hz ini tetap jauh lebih banyak frame unik per detik ~90+ vs ~50 pada ColorOS 60fps).
- Paksa `gpu_min_clock=676000` (test3 gpu676): 364 frames/3.46 s, 57 duplikat mpdecimate (15.7%) vs baseline run yang sama 24/367 (6.5%) — tidak membaik; clock memang sudah naik 494–676 MHz saat aktif. Setelah tes dikembalikan ke 130000.
- Blur off AOSP (test6 noblur2): Total missed +7, GPU missed +0, busy avg 18.4%/max 62% — identik dengan base3 (18.8%/62%). mpdecimate dup 6.4% vs 15.5% (variasi run), tidak signifikan.
- **Lock 60 Hz tidak valid**: `settings put system min_refresh_rate 60.000004` + `peak_refresh_rate 60.000004` membuat `activeMode` 60 Hz sesaat, tetapi begitu Settings diluncurkan `mActiveSfDisplayMode` kembali `vsyncRate=120.00001` (R4/R5 `mode_before=vsyncRate=120.00001`). `settings put system oplus_customize_screen_refresh_rate 1` juga tidak menurunkan mode (tetap 120 Hz). Key asli `oplus_customize_screen_refresh_rate` (sempat bernilai 3) & `oplus_refreshrate_override=1` adalah override ColorOS; `multi_device_reduce_refresh_rate` memuat `virtual:com.oplus.screenrecorder,3` tetapi selama R1–R5 mode fisik tetap 120 Hz. Ini juga menjelaskan tes lama: lonjakan Total missed +276 terjadi karena SF berpindah mode/ekspektasi 60 vs 120, bukan karena berjalan di 60 Hz.

### B4. Mekanisme yang paling konsisten dengan bukti
1. Virtual display ColorOS minta 60 Hz, panel fisik berjalan 120 Hz, dan komposisi keduanya dilakukan GPU (dua target komposisi; GPU busy naik ~16% -> ~19% avg / 62–67% peak).
2. SF tidak melaporkan GPU missed frame (0) dan Total missed kecil, jadi GPU tidak kewalahan; tetapi sampling 60 Hz virtual display terhadap buffer aplikasi/panel 120 Hz + latensi komposisi GPU menghasilkan ~1 dari 6–7 frame virtual identik dengan frame sebelumnya.
3. Hardware writeback/HWFC decon (yang bisa menghilangkan komposisi GPU & memberi cadence tepat) hanya aktif lewat VDS/repeater — dan itu tidak tersedia (bagian A).
4. Blur dan frekuensi GPU bukan penyebab di Settings (tidak ada perubahan berarti).

## C. Rekomendasi Terurut (Risiko + Rollback)

1. **[WAJIB, risiko 0] Pertahankan `debug.sf.enable_hwc_vds=false`.**
   - Rollback/verifikasi: `adb -s <DEVICE_SERIAL> shell "su -c 'setprop debug.sf.enable_hwc_vds false; setprop ctl.restart surfaceflinger'"`, lalu cek `getprop debug.sf.enable_hwc_vds` = false dan rekam 1 s.
2. **[Rendah, opsional] Jangan andalkan disable blur untuk Settings.**
   - `settings put global disable_window_blurs 1` hanya berguna untuk scene ber-blur (launcher/App Drawer/QS), belum terbukti di Settings; rollback: `settings delete global disable_window_blurs`.
3. **[Rendah, workaround] Gunakan perekam yang meminta virtual display 120 Hz** (mis. AOSP `screenrecord` / aplikasi yang menyetel refresh rate virtual display 120 Hz). Terbukti menghasilkan ~107 fps dengan ~12.8% frame identik (konten unik ~2x ColorOS recorder 60fps). Bukan perbaikan sistem; tidak mengubah setting apa pun.
4. **[Jangan] Paksa `gpu_min_clock=676000`** (tidak memperbaiki, boros daya) dan **jangan paksa 60 Hz via settings** (diabaikan ColorOS untuk Settings). Rollback bila pernah: `echo 130000 > /sys/kernel/gpu/gpu_min_clock`, `settings delete system min_refresh_rate`, `settings put system peak_refresh_rate 120.00001`.
5. **[Jangka panjang, risiko tinggi] Port userspace client Exynos repeater/remotedisplay dari stok Samsung (SM-G996B OneUI) ke ColorOS** agar `debug.sf.enable_hwc_vds=true` berfungsi: daemon harus membuka `/dev/repeater`, `REPEATER_IOCTL_MAP_BUF` 3 dma-buf (format 1080x2400 sesuai `shared_buffer_info`), `REPEATER_IOCTL_START`, dan terhubung dengan konsumen MFC/HWFC yang sudah ada di kernel. Tidak bisa diselesaikan lewat bind-mount/properti; perlu binary/daemon + uji reboot. Belum dilakukan.
6. **[Jangan sebagai perbaikan utama] Turunkan resolusi rekaman** (ditolak user; hanya mengurangi beban GPU, bukan cadence).

## Perintah Rollback Baseline Lengkap
```
adb -s <DEVICE_SERIAL> shell "su -c 'setprop debug.sf.enable_hwc_vds false; settings delete global disable_window_blurs; settings delete system min_refresh_rate; settings put system peak_refresh_rate 120.00001; settings delete system oplus_customize_screen_refresh_rate; echo 130000 > /sys/kernel/gpu/gpu_min_clock; setprop ctl.restart surfaceflinger'"
adb -s <DEVICE_SERIAL> shell "su -c 'getprop debug.sf.enable_hwc_vds; settings get global disable_window_blurs; settings get system min_refresh_rate; settings get system peak_refresh_rate; cat /sys/kernel/gpu/gpu_min_clock; grep -c screenrecord /proc/self/mountinfo'"
```
Catatan: perintah di atas mengembalikan kondisi baseline; `debug.sf.enable_hwc_vds=false` sudah aktif saat laporan dibuat.

## Artefak Lokal (`work/screenrecord/`)
- Kernel/header: `hwc/repeater_dev.c`, `repeater_buf.c`, `decon_core.c`, `decon.h`, `exynos_repeater.h`, `repeater.h`.
- Disassembly/strings: `hwc_vd_dis.txt`, `hwc_vd_dis2.txt`, `hwc_vd_strings.txt`, `hwc_props_out.txt`, `hwc_strings.txt`.
- Tes & bukti: `test3_out.txt`, `test4_out.txt`, `test6_out.txt`, `test_vds_out.txt`, `diag9_out.txt`, `diag10_out.txt`, `diag11_out.txt`, `rec_test_out.txt`, `rec_test60_out.txt`, `rate_test_out.txt`.
- Rekaman & stats: `rec_R1..R5.mp4` (+`.csv`, `_uniq.txt`), `sr_base3.mp4`, `sr_noblur2.mp4`, `sr_60lock.mp4`, `frame_diff2.py`, `rec_analyze2.py`, `sf_dump.txt`.

## Addendum (Sesi Lanjutan) — Fix Diterapkan
- **Akar masalah fps rendah di ColorOS recorder ditemukan:** `recording_settings_frame_rate=60` memilih `m6.l` FixedVideoRecorder (`m6.g` FixedRenderTask 60 Hz). Nilai `0` (opsi "Dynamic frame rate") memilih `m6.e` DynamicVideoRecorder (VFR langsung VDS ke encoder, `mFrameRate=120`).
- **Hasil (8× swipe Settings, 6.2–6.4 s):** Fixed 60: 61.25–61.63 fps avg, median 16.0 ms, 62–63 fps di detik scroll, frame unik 41–62/s. VFR 0: 78.66–83.12 fps avg, median 8.7–8.9 ms, 95–119 fps di detik scroll, dup 11–17%, frame unik 79–107/s (~2×). Codec tetap H.264 Baseline L3.1 1080x2400 ~11–14 Mbps, AAC 48 kHz mono.
- **Modul KernelSU:** `/data/adb/modules/coloros_screenrecord_fix/` (sumber `work/screenrecord/module/`): `system.prop` + `post-fs-data.sh` (`debug.sf.enable_hwc_vds=false` via resetprop), `service.sh` (`recording_settings_frame_rate=0` + watcher 60 s), `watcher.sh`, `rollback_screenrecord_fix.sh`. Terpasang & teruji live; belum reboot.
- **On-screen jank:** bimodal 0.65–15.5% antar run di kedua mode; bukan thermal (46–48 °C, cooling 0), bukan karena prioritas thread (renice tidak konsisten), panel tetap 120 Hz. Run bersih setara baseline tanpa rekaman. Belum terisolasi.
- **Rollback:** `su -mm -c "sh /data/adb/modules/coloros_screenrecord_fix/rollback_screenrecord_fix.sh"` (restore `frame_rate=60` + disable modul).
