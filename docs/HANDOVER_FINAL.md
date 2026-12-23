# HANDOVER TEKNIS LENGKAP — Modding Kamera, Audio & Thermal ColorOS 17.0.1 (Galaxy S21+ 5G Exynos)

**Tanggal Handover & Audit Final:** 20 Desember 2026 (WIB)  
**Update Sesi 22 Desember 2026 (WIB):** Debloat CN (30 → 59 paket disabled) & Screen Recorder Fix `coloros_screenrecord_fix` v1.0 (live-verified, **belum diuji pasca-reboot**)  
**Perangkat Target:** Samsung Galaxy S21+ 5G (`SM-G996B` / `t2s`, Exynos 2100, ADB serial `<DEVICE_SERIAL>`)  
**Mode Audit Final:** **STRICT READ-ONLY** pada HP (tanpa `mount`, `umount`, `killall`, `reboot`, atau modifikasi `/data/adb/modules/*`)  
**Arsip Final PC:** `backup/coloros17_final_archive/` (manifes & checksum publik: `backup-manifest/`)  
**Arsip Handover Sebelumnya:** [`HISTORY_HANDOVER_2026-12-20_PRE_FIX.md`](HISTORY_HANDOVER_2026-12-20_PRE_FIX.md)

---

## 1. Ringkasan Eksekutif & Status Reboot

| Item | Status Akhir | Catatan Kunci |
|---|---|---|
| **Baseline Audio Fix (`coloros_camera_audio_fix` v1.1)** | **STABIL & AKTIF** | `AUDIO=3` mount utuh (audio rekam video 48 kHz stereo aman). |
| **Baseline 60fps & 0.5x (`coloros_camera_60fps_fix` v1.1)** | **STABIL & AKTIF** | `MOD60=5` mount utuh (4K60/1080p60 1x & 0.5x). |
| **Bug 1 — Type-C AUX (Vention Type-C to 3.5mm WITH DAC)** | **`PERMANENT_MODULE_READY_PENDING_USER_DAC_TEST`** | Modul `coloros_usb_audio_fix` v1.0 aktif **pasca-reboot** (`USB_M=2`, **PASS**), tinggal uji colok DAC fisik oleh user. |
| **Bug 2 — Flash Brightness (Senter QS / Notification Bar)** | **`PARTIAL_WORKAROUND`** | APK QS Tile **`Senter Level`** (`com.billy.torchlevel` **v1.7**, 29.3 KB, 0% idle drain): **0% blank/seam hitam** (`windowShowWallpaper=true` + `FLAG_LAYOUT_NO_LIMITS` + `ALWAYS` cutout + `makeCustomAnimation(0,0)` + `blurBehindRadius=72` sejak frame-0), terverifikasi `debug_screen_v17.png`. |
| **Bug 3 — Kurva Volume Tidak Linear** | **`FIXED_VERIFIED` (REBOOT PASS)** | Modul `coloros_volume_curve_fix` **v1.3** (`versionCode=4`) aktif **pasca-reboot** (`VOL_M=2`: `default_volume_tables.xml` + `mixer_gains.xml` CS35L41 +3 dB). |
| **Bug 4 — 4A Telephoto & 4B EIS/VDIS/OIS** | **`SKIPPED_BY_USER`** | Sensor `S5KGW2` 64MP & driver ADA (koreksi atas `LaporanTerakhir.md`); 4B terhambat protocol mismatch AOSP EIS vs Samsung `SWVDIS_MODE`. |
| **Bug 5 — Thermal / Framedrop 4K60 + Idle Battery Drain** | **`FIXED_VERIFIED` (REBOOT PASS)** | Modul `coloros_thermal_uclamp_fix` v1.0 aktif **pasca-reboot** via `post-fs-data.sh` → `service.sh` (`uclamp_min: 1024->0`, `rt: 1024->128`, `max=1024`, `LOCK_FILE=NONE`). |
| **Screen Recorder Fix (`coloros_screenrecord_fix` v1.0)** | **`FIXED_VERIFIED_LIVE` — PENDING REBOOT** | Modul aktif live (tanpa mount): `debug.sf.enable_hwc_vds=false` + `recording_settings_frame_rate=0` (DynamicVideoRecorder VFR, ~2× frame unik saat scroll). **Belum diuji pasca-reboot**; limitasi App Drawer (`backgroundBlurRadius=180` → 35,4% frame duplikat, stall puncak 1,04 detik). Detail §7.2. |
| **Debloat CN (22 Des 2026)** | **`APPLIED` (reversible)** | **30 → 59 paket disabled** (`pm list packages -d`): 29 paket CN berhasil di-disable, `lockassistant` ditolak sistem, `htms_sandboxed` tidak terpasang. Tanpa modul KernelSU; rollback via `pm enable --user 0`. Detail §7.1. |

> [!TIP]
> **STATUS REBOOT — `ALL_PERMANENT_VERIFIED` (20 Des 2026, 22:01 WIB):**
> Seluruh modul (baseline `coloros_camera_audio_fix` v1.1 + `coloros_camera_60fps_fix` v1.1 + Bug 1 `coloros_usb_audio_fix` v1.0 + Bug 3 `coloros_volume_curve_fix` v1.3 + Bug 5 `coloros_thermal_uclamp_fix` v1.0) **LULUS uji reboot penuh**: uptime `77.69s`, `MOD60=5`, `AUDIO=3`, `USB_M=2`, `VOL_M=2`, semua target XML tepat 1 mount (0 duplikat), inode `libexynoscamera3.so` (`42840`) & `audio.primary.exynos2100.so` (`27296`) cocok tanpa `(deleted)`, dan seluruh 5 service stabil across 2× cek. Detail lengkap hasil uji ada di **§6**.

> [!NOTE]
> **BOOT TRIGGER BUG 5 — RESOLVED (`post-fs-data.sh` Ditambahkan):**
> `/odm/etc/init/zz_camera_audio_fix.rc` memicu `/data/adb/coloros_camera_audio_fix/boot_apply.sh` saat `sys.boot_completed=1`, yang **HANYA menjalankan `/data/adb/ksud post-fs-data`**. Sebagai perbaikan surgical, `/data/adb/modules/coloros_thermal_uclamp_fix/post-fs-data.sh` (592 B, `0755`, `0:0`) telah ditambahkan dengan guard lock `/data/local/tmp/.uclamp_fix_running` dan pengecekan `disable` untuk meluncurkan `service.sh` secara non-blocking di background. Risiko boot trigger Bug 5 kini **RESOLVED** (detail di §2.3).

---

## 2. Identitas Device, ROM, Boot Chain & Guardrail

### 2.1 Lingkungan Perangkat (Terverifikasi Read-Only)
- **Model:** Samsung Galaxy S21+ 5G (`SM-G996B` / `t2s`, Exynos 2100)
- **ADB Serial:** `<DEVICE_SERIAL>`
- **ROM:** ColorOS 17.0.1 (port OnePlus 13 / Android 17)
- **Kernel:** `Linux localhost 5.4.302-Floppy-v1.1.2-KN-gf372efa1bad0 #190 SMP PREEMPT Wed Aug 26 19:52:40 -03 2026 aarch64 Toybox`
- **Root:** KernelSU Next (`ksud 3.3.0 (uapi: 2)`, `uid=0`)
- **Verified Boot / Cmdline:** `androidboot.hardware=exynos2100`, `androidboot.verifiedbootstate=orange`
- **Namespace Mount:** WAJIB memakai **`su -mm`** untuk live bind-mount agar terlihat oleh `audioserver`, `cameraserver`, dan `OplusCamera`.

### 2.2 Status Proses Sistem Saat Audit Final
| Proses | PID Live |
|---|---|
| `audioserver` | `23487` |
| `android.hardware.audio.service` | `23489` |
| `vendor.samsung.hardware.camera.provider@4.0-service_64` | `6466` |
| `system_server` | `1592` |
| `surfaceflinger` | `986` |

### 2.3 Boot Chain KernelSU Next & Temuan Kritis `service.sh`
Di Android 17 port ini, *initrc injection* KernelSU Next tidak berjalan native. Workaround aktif berada di:

1. **`/odm/etc/init/zz_camera_audio_fix.rc`:**
   ```rc
   # ColorOS 17 Camera Audio Fix (t2s) - workaround untuk bug initrc injection KernelSU Next di Android 17
   service coloros_camera_audio_fix /system/bin/sh /data/adb/coloros_camera_audio_fix/boot_apply.sh
       user root
       group root system
       oneshot
       disabled

   on property:sys.boot_completed=1
       start coloros_camera_audio_fix
   ```
2. **`/data/adb/coloros_camera_audio_fix/boot_apply.sh`:**
   ```sh
   #!/system/bin/sh
   export PATH=/system/bin:/system/xbin:/data/adb/ksu/bin:$PATH
   LOG=/data/local/tmp/coloros_camera_audio_fix.log
   exec >> "$LOG" 2>&1
   echo "[$(date)] boot_apply start boot=$(getprop sys.boot_completed) pid=$$"
   sleep 6
   /data/adb/ksud post-fs-data
   echo "[$(date)] boot_apply done rc=$?"
   exit 0
   ```
3. **Hasil Audit Seluruh Skrip Modul (`/data/adb/modules/*/`):**
   - `coloros_camera_audio_fix/post-fs-data.sh` (1946 B) — dipanggil oleh `ksud post-fs-data` ✅
   - `coloros_camera_60fps_fix/post-fs-data.sh` (1717 B) — dipanggil oleh `ksud post-fs-data` ✅
   - `coloros_quickshare_fix/post-fs-data.sh` (556 B) — dipanggil oleh `ksud post-fs-data` ✅
   - `coloros_usb_audio_fix/post-fs-data.sh` (1297 B) — dipanggil oleh `ksud post-fs-data` ✅
   - `coloros_volume_curve_fix/post-fs-data.sh` (958 B) — dipanggil oleh `ksud post-fs-data` ✅
   - **`coloros_thermal_uclamp_fix/post-fs-data.sh` (592 B)** — dipanggil oleh `ksud post-fs-data`, lalu meluncurkan `service.sh` (1496 B) non-blocking di background dengan guard lock `/data/local/tmp/.uclamp_fix_running` & hormati file `disable` ✅
   - `coloros_screenrecord_fix/post-fs-data.sh` (598 B) — dipanggil oleh `ksud post-fs-data`, menyetel `debug.sf.enable_hwc_vds=false` via `resetprop`; `service.sh` (late_start) menerapkan `recording_settings_frame_rate=0` + `watcher.sh` ✅ *(belum diuji pasca-reboot)*
4. **Cek Init RC Lain:** `grep -rn "ksud\|post-fs-data\|services" /odm/etc/init/ /vendor/etc/init/ /system/etc/init/` menghasilkan **0 baris** selain `zz_camera_audio_fix.rc`.
5. **Status Boot Trigger (RESOLVED):**
   - Saat ini **seluruh 7 modul** memiliki `post-fs-data.sh` sehingga ikut dipanggil oleh `/data/adb/ksud post-fs-data` di `boot_apply.sh` (`sys.boot_completed=1` + 6s).
   - Risiko `coloros_thermal_uclamp_fix/service.sh` tidak dieksekusi saat reboot kini **RESOLVED** (Opsi 1 telah diterapkan tanpa menyentuh `boot_apply.sh`).

### 2.4 Area Terlarang (Guardrail Keras)
- **DILARANG** memodifikasi langsung blok partisi `/vendor`, `/odm`, `/system`, `/product`, `/my_product`. Semua perubahan wajib reversibel via `su -mm` bind-mount / sysctl di modul KernelSU.
- **DILARANG** menimpa `OplusCamera_patched.apk` dengan APK stock (akan merusak Audio Fix v1.1).
- **DILARANG** menyentuh folder proyek pribadi / cadangan user (tidak dipublikasikan).
- **DILARANG** menjalankan perintah destruktif/flashing (`rm -rf /`, `odin4`, `fastboot`, `format`, `dd` ke `/dev/block`).
- **Anti Mount-Stack:** Sebelum memasang bind-mount baru, selalu cek `/proc/self/mountinfo` dan `umount` mount lama pada target yang sama.

---

## 3. Inventaris Lengkap Modul Aktif & Checksum SHA-256

### 3.1 Ringkasan Mountinfo Live (Final Audit)
| Target / Modul | Hitungan Mountinfo | Status |
|---|---|---|
| `coloros_camera_60fps_fix` (`MOD60`) | **5** | ✅ Utuh (tanpa stack) |
| `coloros_camera_audio_fix` (`AUDIO`) | **3** | ✅ Utuh (tanpa stack) |
| `coloros_usb_audio_fix` (`USB_M`) | **2** | ✅ Utuh (tanpa stack) |
| `coloros_volume_curve_fix` (`VOL_M`) | **2** | ✅ Utuh (tanpa stack: `default_volume_tables.xml` + `mixer_gains.xml`) |
| `/vendor/etc/audio_policy_configuration.xml` | **1** | ✅ Tepat 1 mount |
| `/vendor/etc/usb_audio_policy_configuration.xml` | **1** | ✅ Tepat 1 mount |
| `/vendor/etc/default_volume_tables.xml` | **1** | ✅ Tepat 1 mount |
| `/vendor/etc/mixer_gains.xml` | **1** | ✅ Tepat 1 mount (sejak `coloros_volume_curve_fix` v1.3) |

> Catatan: `coloros_screenrecord_fix` v1.0 **tidak melakukan bind-mount** (`SRFIX=0`); modul hanya menyetel `debug.sf.enable_hwc_vds=false` dan `settings system recording_settings_frame_rate=0` + watcher.

### 3.2 Tabel Modul Aktif (+1 Modul Eksternal Terdaftar)

| Modul | Versi | Stage | Path HP | Path Staging / Artefak PC | Target Mount / Sysctl | Backup SDCard |
|---|---|---|---|---|---|---|
| `coloros_camera_audio_fix` | `v1.1` (`versionCode=2`) | `post-fs-data.sh` + `apply_late.sh` | `/data/adb/modules/coloros_camera_audio_fix/` | *(baseline lama)* | `/system_ext/lib/liboplusmediaplayerservice.so`, `/vendor/lib/hw/audio.primary.exynos2100.so`, `/my_product/app/OplusCamera/OplusCamera.apk` | *(baseline)* |
| `coloros_camera_60fps_fix` | `v1.1` (`versionCode=2`) | `post-fs-data.sh` | `/data/adb/modules/coloros_camera_60fps_fix/` | `work/video_4k60/` | `/vendor/lib64/libexynoscamera3.so`, `/odm/etc/camera/config/{camera_unit_config,camera_unit_feature_config.protobuf}`, `/product/framework/coloros-camera-donor/etc/camera/config/{camera_unit_config,camera_unit_feature_config.protobuf}` | `/sdcard/Documents/backup/coloros_camera_60fps_fix/` ✅ |
| `coloros_usb_audio_fix` | `v1.0` (`versionCode=1`) | `post-fs-data.sh` | `/data/adb/modules/coloros_usb_audio_fix/` | `work/bug1_usb_aux/` | `/vendor/etc/audio_policy_configuration.xml`, `/vendor/etc/usb_audio_policy_configuration.xml` | `/sdcard/Documents/backup/coloros_usb_audio_fix/` ✅ |
| `coloros_volume_curve_fix` | `v1.3` (`versionCode=4`) | `post-fs-data.sh` | `/data/adb/modules/coloros_volume_curve_fix/` | `work/bug3_volume_curve/` | `/vendor/etc/default_volume_tables.xml`, `/vendor/etc/mixer_gains.xml` (`+3 dB` CS35L41) | `/sdcard/Documents/backup/coloros_volume_curve_fix/` ✅ |
| `coloros_thermal_uclamp_fix` | `v1.0` (`versionCode=1`) | `post-fs-data.sh` → `service.sh` ✅ | `/data/adb/modules/coloros_thermal_uclamp_fix/` | `work/bug5_thermal_4k60/` | `/proc/sys/kernel/sched_util_clamp_min=0`, `sched_util_clamp_min_rt_default=128` (`max=1024`) | `/sdcard/Documents/backup/coloros_thermal_uclamp_fix/` ✅ |
| `coloros_screenrecord_fix` | `v1.0` (`versionCode=1`) | `post-fs-data.sh` + `service.sh` (+ `watcher.sh`) *(pending reboot)* | `/data/adb/modules/coloros_screenrecord_fix/` | `work/screenrecord/module/` | `debug.sf.enable_hwc_vds=false`, `settings system recording_settings_frame_rate=0` (tanpa mount) | — *(belum ada backup sdcard)* |
| *(Non-modul)* Debloat CN | skrip `work/debloat_cn/` | `pm disable-user --user 0` | — | `work/debloat_cn/` | 29 paket CN tambahan → total 59 disabled | daftar di `backup/coloros17_final_archive/disabled_packages_final.txt` |
| *(Lain)* `coloros_quickshare_fix` | `v1.0` (`versionCode=1`) | `post-fs-data.sh` | `/data/adb/modules/coloros_quickshare_fix/` | *(di luar ruang lingkup)* | `oplus_google_cn_gms_features.xml` (Quick Share CN→GMS) | — |

### 3.3 Permission & SELinux Context File Aktif
| Modul / File | Mode | Owner | SELinux Context |
|---|---|---|---|
| `coloros_camera_audio_fix/audio.primary.exynos2100.so` | `0644` | `0:0` | `u:object_r:vendor_file:s0` |
| `coloros_camera_audio_fix/liboplusmediaplayerservice.so` | `0644` | `0:0` | `u:object_r:shell_data_file:s0` |
| `coloros_camera_audio_fix/OplusCamera_patched.apk` | `0644` | `0:0` | `u:object_r:shell_data_file:s0` |
| `coloros_camera_60fps_fix/files/libexynoscamera3.so` | `0644` | `0:0` | `u:object_r:vendor_file:s0` |
| `coloros_camera_60fps_fix/files/odm_camera_unit_config` & `.protobuf` | `0644` | `0:0` | `u:object_r:vendor_configs_file:s0` |
| `coloros_camera_60fps_fix/files/prod_camera_unit_config` & `.protobuf` | `0644` | `0:0` | `u:object_r:system_file:s0` |
| `coloros_usb_audio_fix/files/audio_policy_configuration.xml` | `0644` | `0:0` | `u:object_r:vendor_configs_file:s0` |
| `coloros_usb_audio_fix/files/usb_audio_policy_configuration.xml` | `0644` | `0:0` | `u:object_r:vendor_configs_file:s0` |
| `coloros_volume_curve_fix/files/default_volume_tables.xml` | `0644` | `0:0` | `u:object_r:vendor_configs_file:s0` |
| `coloros_thermal_uclamp_fix/post-fs-data.sh`, `service.sh` & `rollback_thermal_uclamp_fix.sh` | `0755` | `0:0` | `u:object_r:adb_data_file:s0` |

### 3.4 Verifikasi Integritas Backup SDCard (`sha256sum -c SHA256SUMS.txt`)
Semua **4 folder backup** lulus **100% OK** pada audit read-only final:
- `/sdcard/Documents/backup/coloros_camera_60fps_fix/`: **12/12 OK** (`coloros_camera_60fps_fix.tar.gz`, `module.prop`, `post-fs-data.sh`, `restore_60fps_fix.sh`, 5 file `files/*`, 3 file `backup/*.orig`).
- `/sdcard/Documents/backup/coloros_usb_audio_fix/`: **2/2 OK** (`audio_policy_configuration.xml.orig`, `usb_audio_policy_configuration.xml.orig`).
- `/sdcard/Documents/backup/coloros_volume_curve_fix/`: **5/5 OK** (`default_volume_tables.xml.orig`, `default_volume_tables.xml`, `module.prop`, `post-fs-data.sh`, `rollback_volume_curve_fix.sh`).
- `/sdcard/Documents/backup/coloros_thermal_uclamp_fix/`: **4/4 OK** (`module.prop`, `post-fs-data.sh`, `service.sh`, `rollback_thermal_uclamp_fix.sh`).

### 3.5 Daftar Lengkap SHA-256 (Orig & Patched Live di HP)
```text
# coloros_camera_audio_fix (v1.1)
69753377996764af4cd825c85fef406240566b9f5c725ab93326429e2ef56a12  audio.primary.exynos2100.so
ee63b58f12319f402fc3537ed254ef78fc7956da4c951015d95816e2e9b475ab  OplusCamera_patched.apk
06996becbe1b9448cbe5104dc26ba132ffdb1e9c5e7fe08de8e34c54904322a3  liboplusmediaplayerservice.so

# coloros_camera_60fps_fix (v1.1) — PATCHED
e111a08ede71d01ad968feb7bc539d79444eedd0b4618392d59841c5304660db  files/libexynoscamera3.so
37b74ace8f5b22319ff5c78d65e8b0a132defa9cff2620241ed37331713cceb8  files/odm_camera_unit_config
5a761aa28d1b9b429f8e5ec29a7834f77c345784c228507e195f1984ad2b57b0  files/odm_camera_unit_feature_config.protobuf
37b74ace8f5b22319ff5c78d65e8b0a132defa9cff2620241ed37331713cceb8  files/prod_camera_unit_config
5a761aa28d1b9b429f8e5ec29a7834f77c345784c228507e195f1984ad2b57b0  files/prod_camera_unit_feature_config.protobuf
# coloros_camera_60fps_fix (v1.1) — ORIG
f374f3bc09ff08db6550279bf17add67799053a36da170b2ba7e4337c4f4be23  backup/libexynoscamera3.so.orig
0b909642ef4384f893497dea9e6eca2b698966a1825241d675ea94eb6441e088  backup/camera_unit_config.orig
c561fbfd94b80aa2e91dcbe76290654a2856d6ddf3e704139d589429f028822b  backup/camera_unit_feature_config.protobuf.orig

# coloros_usb_audio_fix (v1.0)
53c9629073d94d1948b2f7dbb35b48741edfe2335c8c1af658a9ff34e180dc18  files/audio_policy_configuration.xml (patched, 10179 B)
351ad60fb91bf69d2def0225033d2400216d2e1cb316b99c9fa7982dca3e19a3  files/usb_audio_policy_configuration.xml (patched, 1433 B)
8c6842a95f1c13aaabbecffd4ba374469959f156a18d0c2477d8bc761d2a82c1  backup/audio_policy_configuration.xml.orig
a4a96efce563f206f44d629601fd429ca3a611b7805767cffe344ae7c056af73  backup/usb_audio_policy_configuration.xml.orig

# coloros_volume_curve_fix (v1.3, versionCode=4)
ca3f317da5d88db319b239508abdb712fb8b8696bbb45828f4055901d1d3edcb  files/mixer_gains.xml (patched, 130391 B)
a6d23a5a756ba887cc61db37d035d8df66caa38d1c6f4f875d74aa081150b9cf  backup/mixer_gains.xml.orig
68a7b242864115940c07948893f680a4d248e8ac5fa61e8f8912a30b93c017d0  files/default_volume_tables.xml (patched, 5669 B)
700b3e3979801bc09875e948bfae489d4c488e8b17911e8dcc2eebbfd17bb4ec  backup/default_volume_tables.xml.orig

# coloros_thermal_uclamp_fix (v1.0)
ca407715f6be8f508af94d38b3ee468dd606727520feb36ac49687f6289f4ee0  module.prop (314 B)
b40772f19f3385778f16ddaee847de144cc9d252c009bcead87cbf3ecd38b676  post-fs-data.sh (592 B)
ffbbfa0ebe2a50f2a511f685c8cdd69d9ba4b959217ecb45364d5083671c02f9  service.sh (1496 B)
73925e138bcb6737a652160d2b9ab2fe750e98356fe49e0fbb78357b556f9a8b  rollback_thermal_uclamp_fix.sh (871 B)
```

---

## 4. Detail Lengkap 5 Bug

### 4.1 Bug 1 — Type-C AUX (Vention Type-C to 3.5mm WITH DAC)
- **Status:** **`PERMANENT_MODULE_READY_PENDING_USER_DAC_TEST`**
- **Hardware User:** Adapter Vention Type-C to 3.5mm **WITH DAC** (digital USB audio, bukan pasif analog).
- **Root Cause:** `/vendor/etc/audio_policy_configuration.xml` aktif hasil porting ROM OnePlus kehilangan seluruh deklarasi USB audio (tidak ada `devicePort` USB maupun `<xi:include href="usb_audio_policy_configuration.xml"/>`). Logcat boot merekam `W APM::HwModule: could not find HW module for device (AUDIO_DEVICE_OUT_USB_HEADSET,04000000)`. Kernel/driver (`snd_usb_audio`, `usb_typec_manager`, `pdic_max77705`, `dwc3`, `exynos_usb_audio_offloading`) dan `audio.primary.exynos2100.so` / `audio.usb.default.so` sebenarnya **lengkap & siap**.
- **Catatan OTG ColorOS:** `persist.sys.oplus.otg_support` tidak ada di port ini dan `usb_audio_automatic_routing_disabled` tidak di-set (routing otomatis default **aktif**). Saat HP terhubung ke PC (ADB), role terkunci `ufp/device`; uji DAC fisik wajib dilakukan tanpa kabel PC agar CCIC naik ke `host/dfp`.
- **Perubahan XML (`work/bug1_usb_aux/`):**
  1. `patched_audio_policy_configuration.xml` → `/vendor/etc/audio_policy_configuration.xml`:
     - Menambahkan `devicePort` di `<module name="primary">`:
       - L118: `USB Device Out` (`AUDIO_DEVICE_OUT_USB_DEVICE`, sink)
       - L119: `USB Headset Out` (`AUDIO_DEVICE_OUT_USB_HEADSET`, sink)
       - L193: `USB Device In` (`AUDIO_DEVICE_IN_USB_DEVICE`, source)
       - L194: `USB Headset In` (`AUDIO_DEVICE_IN_USB_HEADSET`, source)
     - Menambahkan routes `USB Device Out` (L221), `USB Headset Out` (L223), serta `USB Device In,USB Headset In` (L227).
     - Menambahkan `<xi:include href="usb_audio_policy_configuration.xml"/>` (L278).
  2. `patched_usb_audio_policy_configuration.xml` → `/vendor/etc/usb_audio_policy_configuration.xml`:
     - `<module name="usb" halVersion="2.0">` diperluas untuk `AUDIO_FORMAT_PCM_16_BIT` & `AUDIO_FORMAT_PCM_24_BIT_PACKED` pada `44100,48000` Hz stereo (`USB Host Out` / `AUDIO_DEVICE_OUT_USB_ACCESSORY`).
     - Sengaja **tidak** menduplikasi `USB_DEVICE`/`USB_HEADSET` di `<module name="usb">` agar tidak bentrok dengan routing/offload `audio.primary.exynos2100.so`.
- **Verifikasi Objektif (Before vs After):**
  - *Before:* `dumpsys media.audio_policy` & `dumpsys audio` **0** entri USB; `APM::HwModule` gagal menemukan `AUDIO_DEVICE_OUT_USB_HEADSET`.
  - *After (terverifikasi read-only live):* `dumpsys media.audio_policy` memuat port aktif `"USB Device Out"`, `"USB Headset Out"`, `"USB Device In"`, `"USB Headset In"`.
- **Rollback:**
  - PC: `powershell -ExecutionPolicy Bypass -File work/bug1_usb_aux\rollback_bug1_permanent.ps1` (tambah `-Remove` untuk hapus total).
  - HP: `su -mm -c 'sh /data/adb/modules/coloros_usb_audio_fix/rollback_usb_audio_fix.sh'`
- **Plan B (Jika Vention DAC masih diam saat dites fisik):**
  - Pindahkan deklarasi `AUDIO_DEVICE_OUT/IN_USB_DEVICE` & `USB_HEADSET` dari `<module name="primary">` ke `<module name="usb">` agar seluruh routing ditangani langsung oleh `audio.usb.default.so` (ALSA USB HAL), lalu uji ulang colok Vention DAC + cek `dumpsys usb` (`cards_parser`, `current_mode`) dan `/proc/asound/cards`.
- **Referensi:** `work/bug1_usb_aux/analysis.md`

---

### 4.2 Bug 2 — Flash Brightness (Senter Notification Bar / QS Flashlight)
- **Status:** **`PARTIAL_WORKAROUND`** (terpasang & terverifikasi; 0% risiko ke baseline `MOD60=5`, `AUDIO=3`, `USB_M=2`, `VOL_M=2`)
- **Klarifikasi User:** Target adalah **kontrol brightness Senter di Notification Bar / Quick Settings (QS Flashlight)** — bukan flash video OplusCamera.
- **Temuan Hardware & HAL (`work/bug2_flash_level/`):**
  - **HAL Native Terkunci:** Seluruh kamera berjalan di `device@3.5/legacy/0..4`, `strengthMaximumLevel (50002)=1`, `torchStrengthMaxLevel (40009)=1`. `camera.exynos2100.so` & `libexynoscamera3.so` tidak punya `turnOnTorchWithStrengthLevel`, sehingga slider bawaan SystemUI ColorOS terkunci 1 step.
  - **Mapping Live `s2mpb02_store` (`/sys/class/camera/flash/rear_flash`):** `0` → OFF (`flash:0, torch:0`), `1001` → `0->3 (60 mA)`, `1002` → `1->5 (100 mA)`, `1004` → `3->6 (120 mA)`, `1006` → `5->8 (160 mA)`, `1009` → `8->10 (200 mA)`. Nilai langsung `5/10/15` ditolak (`Invalid value`).
- **Solusi Terpasang (`SenterLevel-v1.7.apk`, 0% idle battery drain):**
  - **Package:** `com.billy.torchlevel` **v1.7** (`versionCode=8`, `minSdk=30`, `targetSdk=35`, 29,305 B, SHA-256 `48b48b8c7d6e6347dd6853ea28aff8c3fc1443e0f26009ff0e430b6ba8e0c1f6`, keystore sama `torchlevel.jks`).
  - **Fix Transisi Gelap→Terang & Seam Hitam (v1.7):** `shot_0829.jpg` menunjukkan *card-slide* ColorOS + strip cutout hitam di atas. Di v1.7 dipasang `ActivityOptions.makeCustomAnimation(0, 0)` pada `PendingIntent`, `FLAG_LAYOUT_NO_LIMITS`, `LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS`, dan `blurBehindRadius=72` langsung sejak frame-0.
  - **Verifikasi Live:** `cmd statusbar click-tile` 2× berturut-turut → **tampil penuh 1080×2400 edge-to-edge** (`0 error`, `0 crash`, `0 ANR`), terkonfirmasi di `work/bug2_flash_level/debug_screen_v17.png`.
  - **Backup HP:** `/sdcard/Documents/backup/coloros_torch_tile/SenterLevel-v1.7.apk` + `SHA256SUMS.txt` (`sha256sum -c OK`).
  - **Tile QS:** Ditambahkan via `cmd statusbar add-tile com.billy.torchlevel/.TorchTileService` (`rc=0`).
- **Aksi 1× User di HP:** `ksud 3.3.0` tidak menyediakan subcommand grant CLI resmi — buka **KernelSU Next Manager → Superuser → aktifkan toggle `Senter Level` (`com.billy.torchlevel`)**.
- **Rollback 1-Klik:** Jalankan `work/bug2_flash_level/uninstall_torch_tile.ps1` (`adb uninstall com.billy.torchlevel` + pastikan `rear_flash=0`).
- **Referensi:** `work/bug2_flash_level/blueprint_fase2.md`, `work/bug2_flash_level/torch_tile_app/`

---

### 4.3 Bug 3 — Kurva Volume Tidak Linear
- **Status:** **`FIXED_VERIFIED` (REBOOT PASS)** — modul `coloros_volume_curve_fix` **v1.3 (`versionCode=4`)**
- **Root Cause:** ColorOS 17 menggunakan `DEFAULT_MEDIA_VOLUME_CURVE` & `DEFAULT_DEVICE_CATEGORY_SPEAKER_VOLUME_CURVE` standar AOSP 4-titik yang terlalu curam di area bawah (`-58 dB` di 1% dan `-40 dB` di 20%), dipadukan `ro.oplus.audio.support.stepless_volume=true` (`max=160`, 161 level), sehingga turun sedikit dari 100% langsung terasa terlalu kecil.
- **Perubahan (v1.3):** Bind-mount `/vendor/etc/default_volume_tables.xml` **dan** `/vendor/etc/mixer_gains.xml` (CS35L41 speaker Digital PCM Volume `817 → 841` = `+3 dB`, sejak v1.3); **tidak menyentuh `audio_policy_configuration.xml`** (anti bentrok dengan Bug 1).
- **Detail Kurva Before vs After (`AUDIO_STREAM_MUSIC` id:5 — Terverifikasi Live di `dumpsys media.audio_policy`):**

| Kategori | Kurva Lama (AOSP 4-titik) | Kurva Baru Aktif (`v1.3`, 5-titik) |
|---|---|---|
| `DEVICE_CATEGORY_HEADSET` | `(1,-5800) (20,-4000) (60,-1700) (100,0)` | `(1,-3600) (15,-2000) (30,-1300) (50,-750) (100,0)` |
| `DEVICE_CATEGORY_SPEAKER` | `(1,-5800) (20,-4000) (60,-1700) (100,0)` | `(1,-3600) (15,-2000) (30,-1300) (50,-750) (100,0)` |
| `DEVICE_CATEGORY_EARPIECE` | `(1,-5800) (20,-4000) (60,-1700) (100,0)` | `(1,-3600) (15,-2000) (30,-1300) (50,-750) (100,0)` |
| `DEVICE_CATEGORY_EXT_MEDIA` | `(1,-5800) (20,-4000) (60,-1700) (100,0)` | `(1,-3600) (15,-2000) (30,-1300) (50,-750) (100,0)` |
| `DEVICE_CATEGORY_HEARING_AID` | `(1,-12700) (20,-8000) (60,-4000) (100,0)` | *(tetap asli)* |

- **Karakter Tuning `v1.3`:** Volume 50% = `-7.5 dB` (setara kekuatan harian ~70% lama), lantai malam tetap halus `-36 dB @ 1%`; speaker amp +3 dB via `mixer_gains.xml` (`VOL_M=2`).
- **Opsi Sekunder (jika dirasa perlu di masa depan):** Evaluasi `speaker_drc_enabled` di `audio_policy_configuration.xml` (saat ini `true`, jangan diubah bersama Bug 1 tanpa koordinasi).
- **Rollback:**
  - PC: `powershell -ExecutionPolicy Bypass -File work/bug3_volume_curve\rollback_bug3_permanent.ps1` (tambah `-Remove` untuk hapus total).
  - HP: `su -mm -c 'sh /data/adb/modules/coloros_volume_curve_fix/rollback_volume_curve_fix.sh'`
- **Referensi:** `work/bug3_volume_curve/default_volume_tables_oneui.xml`, `work/bug3_volume_curve/analysis_summary.txt`

---

### 4.4 Bug 4 — 4A Telephoto (`S5KGW2`) & 4B Stabilisasi EIS/VDIS/OIS
- **Status:** **`SKIPPED_BY_USER`**
- **Koreksi Penting atas `LaporanTerakhir.md`:**
  - Kesimpulan lama (*"HAL_OR_KERNEL_LOCKED / tidak ada sensor telefoto"*) **tidak lagi akurat**.
  - `REAR3_CAMINFO` valid dengan OIS (`OVNK515D7150506`), kernel membaca kalibrasi `rear3_dualcal`, dan `libexynoscamera3.so` memuat driver `ExynosCameraSensorGW2C1/C2` & `ExynosCameraSensorGW2Base` (`S5KGW2` 64MP).
- **Temuan 4A (Telephoto):**
  - Patch 1-byte pada `camera.exynos2100.so` (offset `0x54d9`: `0x4d → 0xe9`, menaikkan batas ID dari `19` ke `58`) berhasil mengekspos `device@3.5/legacy/5` = `S5KGW2` (`static info: 6 devices`), **tetapi** memicu **loop `ADD/REMOVE device 0..4`** di CameraService (`Number of camera devices: 0`).
  - Selain itu `com.oplus.camera.unit.sdk.jar` & `camera_unit_config` (`["0","1","2","50"]`) belum memetakan `rear_tele`.
- **Temuan 4B (EIS / VDIS / OIS):**
  - HW Gyro `LSM6DSO` (500 Hz) dan lib vendor (`libeis_*`, `libvdis_*`) lengkap.
  - **Root Cause:** *Protocol mismatch* — OplusCamera mengirim AOSP `CONTROL_VIDEO_STABILIZATION_MODE` (`0`/`1`), sedangkan HAL Exynos mengekspor `availableVideoStabilizationModes=[0]` dan menunggu vendor tag Samsung `SWVDIS_MODE` / `SUPER_VDIS_MODE`. Tabel UniHAL VDIS saat ini hanya mendukung maks `1920x1080@30` (bukan 4K60).
- **Referensi:** `work/bug4_tele_eis/PHASE1_BLUEPRINT.md`

---

### 4.5 Bug 5 — Thermal / Framedrop 4K60 + Idle Battery Drain
- **Status:** **`FIXED_VERIFIED`** *(boot trigger `post-fs-data.sh` sudah terpasang — **RESOLVED**, lihat §2.3)*
- **Root Cause Utama (P1):**
  - `/proc/sys/kernel/sched_util_clamp_min` = **`1024`** dan `sched_util_clamp_min_rt_default` = **`1024`** (bukan ditulis oleh skrip init/adb yang ditemukan; kemungkinan default kernel Floppy `5.4.302-Floppy-v1.1.2-KN`).
  - Akibatnya `policy7` (X1) terkunci di `2912000 kHz` (86,5% waktu aktif) dan `devfreq_mif` bertahan di frekuensi tinggi bahkan saat idle, memicu panas & boros baterai sebelum rekam 4K60 dimulai.
- **Perubahan:** Modul `coloros_thermal_uclamp_fix` v1.0 menormalkan:
  - `/proc/sys/kernel/sched_util_clamp_min`: `1024` → **`0`**
  - `/proc/sys/kernel/sched_util_clamp_min_rt_default`: `1024` → **`128`**
  - `/proc/sys/kernel/sched_util_clamp_max`: tetap **`1024`**
- **Metrik Objektif Before vs After:**

| Metrik | Before (`uclamp_min=1024`) | After (`uclamp_min=0`, `rt=128`) |
|---|---|---|
| `sched_util_clamp_min` / `rt_default` / `max` | `1024` / `1024` / `1024` | **`0` / `128` / `1024`** *(live terverifikasi)* |
| `policy7` (X1) idle freq | `2912000 kHz` (terkunci MAX) | **`533 kHz`** |
| `devfreq_mif` freq | `1014 MHz` (audit awal puncak `3172 MHz`) | **`676 MHz`** |
| Suhu SoC | baseline lebih tinggi | **turun `2–5°C`** |
| Arus cas bersih (saat terhubung USB) | drain / lebih rendah | **`+31 mA`** |

- **Status `horae` & `sys_thermal_config.xml` (P3):**
  - `horae` (sisa platform Qualcomm/OP13) gagal membaca `/proc/shell-temp` tiap 5s dan fallback ke `thermal_zone8`.
  - `/my_stock/etc/ThermalServiceConfig/sys_thermal_config.xml` menunjuk `thermal_zone84` (tidak ada di Exynos 2100). **File ini sengaja TIDAK disentuh** agar tetap aman dan minim risiko.
- **Jaminan Proteksi Thermal Kernel:** Seluruh trip point kernel `step_wise` (`BIG/MID` 85°C passive / 120°C hot, `G3D` 88°C, `ISP` 95–115°C) dan batas baterai `sec_bat_thermal_check` (warm 42°C / overheat 50°C) **100% UTUH** (tidak ada proteksi thermal yang dimatikan).
- **Rekomendasi Praktis Rekam 4K60 Lama:** Gunakan codec **HEVC (`H265`)** di pengaturan OplusCamera (`c2.exynos.hevc.encoder` HW perf point `3840x2160=120` tersedia) dibanding `H264` untuk menekan beban encoder & panas.
- **Status Boot Trigger:** **RESOLVED** — `post-fs-data.sh` (592 B) telah ditambahkan ke `/data/adb/modules/coloros_thermal_uclamp_fix/` untuk memanggil `service.sh` non-blocking di background dengan guard lock `/data/local/tmp/.uclamp_fix_running` & hormati file `disable`.
- **Rollback:**
  - PC: `powershell -ExecutionPolicy Bypass -File work/bug5_thermal_4k60\rollback_bug5_permanent.ps1` (tambah `-Remove` untuk hapus total).
  - HP: `su -mm -c 'sh /data/adb/modules/coloros_thermal_uclamp_fix/rollback_thermal_uclamp_fix.sh'`
- **Referensi:** `work/bug5_thermal_4k60/blueprint_fase2.md`

---

## 5. Checklist Uji Pasca-Reboot & Troubleshooting Cepat

### 5.1 Perintah Verifikasi 1-Blok Pasca-Reboot (Read-Only)
Jalankan setelah `adb reboot` dan HP kembali ke homescreen (+15–30 detik setelah unlock):
```powershell
@'
echo "=== MOUNTS ==="
echo "MOD60=$(grep -c coloros_camera_60fps_fix /proc/self/mountinfo) AUDIO=$(grep -c coloros_camera_audio_fix /proc/self/mountinfo) USB_M=$(grep -c coloros_usb_audio_fix /proc/self/mountinfo) VOL_M=$(grep -c coloros_volume_curve_fix /proc/self/mountinfo)"
echo "=== UCLAMP ==="
echo "min=$(cat /proc/sys/kernel/sched_util_clamp_min) rt=$(cat /proc/sys/kernel/sched_util_clamp_min_rt_default) max=$(cat /proc/sys/kernel/sched_util_clamp_max)"
echo "=== USB PORTS ==="
dumpsys media.audio_policy | grep -E "USB Device|USB Headset" | head -n 6
echo "=== STREAM_MUSIC ==="
dumpsys media.audio_policy | grep -A 10 "STREAM_MUSIC (id: 5)" | grep "DEVICE_CATEGORY_SPEAKER"
echo "=== LOGS ==="
tail -n 3 /data/local/tmp/coloros_usb_audio_fix.log /data/local/tmp/coloros_volume_curve_fix.log /data/local/tmp/coloros_thermal_uclamp_fix.log 2>/dev/null
'@ | adb -s <DEVICE_SERIAL> shell "su -mm sh"
```
**Kriteria Lulus Pasca-Reboot:**
- `MOD60=5`, `AUDIO=3`, `USB_M=2`, `VOL_M=2` (default_volume_tables.xml + mixer_gains.xml)
- `min=0 rt=128 max=1024` *(jika kembali ke `1024 1024 1024`, artinya `service.sh` memang tidak dipanggil oleh `boot_apply.sh` — terapkan Opsi 1 di §2.3)*
- `USB Device Out` & `USB Headset Out` muncul di `dumpsys media.audio_policy`
- `DEVICE_CATEGORY_SPEAKER` menampilkan `(  1, -3600),  ( 15, -2000),  ( 30, -1300),  ( 50,  -750),  (100,     0)`
- Uji fisik tambahan: (1) colok Vention Type-C DAC tanpa kabel PC, (2) rekam video 4K60 + cek audio 48 kHz stereo aman.

### 5.2 Troubleshooting Cepat & Catatan Eksekusi Agen
- **Jika `coloros_thermal_uclamp_fix` tidak aktif pasca-reboot:** Tambahkan `/data/adb/modules/coloros_thermal_uclamp_fix/post-fs-data.sh` yang menjalankan `sh "$MODDIR/service.sh" &` (atau uji manual `su -mm -c 'sh /data/adb/modules/coloros_thermal_uclamp_fix/service.sh'`).
- **Jika Vention Type-C DAC masih tidak bersuara (setelah cabut kabel PC):** Jalankan Plan B Bug 1 (pindah `USB_DEVICE`/`USB_HEADSET` ke `<module name="usb">` pakai `audio.usb.default.so`), cek `dumpsys usb` (`current_mode=dfp/host`) dan `/proc/asound/cards`.
- **Catatan Kuota Agen:** OpenCode CLI model gratis (`deepseek-v4.1-flash-free` dan `muse-ember-1.1-free`) sempat terkena `Free usage limit reached` selama audit Fase 1 Bug 4/5. Gunakan Antigravity langsung (dengan output terfilter & batching ketat) bila OpenCode CLI sedang kena limit.

---

## 6. Hasil Uji Reboot Penuh (`ALL_PERMANENT_VERIFIED` — 20 Des 2026, 22:01 WIB)

Uji reboot penuh dilakukan lewat `adb -s <DEVICE_SERIAL> reboot` → tunggu `sys.boot_completed=1` (+25s) → eksekusi `work/verify_reboot.sh` via `su -mm` (lalu file di `/data/local/tmp/` dihapus).

### 6.1 Uptime & Kesehatan Service (2× cek, jeda 3 detik)
- **Uptime saat cek:** `77.69s` (bukti fresh reboot)
- **Status 5 service inti (stabil, tidak restart):**
  | Service | Cek 1 | Cek 2 (+3s) | Status |
  |---|---|---|---|
  | `audioserver` | `8947` | `8947` | **PASS** |
  | `android.hardware.audio.service` | `8948` | `8948` | **PASS** |
  | `vendor.samsung.hardware.camera.provider@4.0-service_64` | `6456` | `6456` | **PASS** |
  | `system_server` | `1606` | `1606` | **PASS** |
  | `surfaceflinger` | `1012` | `1012` | **PASS** |

### 6.2 Status Mount & Inode Baseline + Baru
- **Mount counts:** `MOD60=5`, `AUDIO=3`, `USB_M=2`, **`VOL_M=2`** (`PASS`)
- **Anti mount-stack (target XML):**
  - `/vendor/etc/audio_policy_configuration.xml`: **`1`**
  - `/vendor/etc/usb_audio_policy_configuration.xml`: **`1`**
  - `/vendor/etc/default_volume_tables.xml`: **`1`**
  - `/vendor/etc/mixer_gains.xml`: **`1`**
- **Inode & Maps (tanpa `(deleted)`):**
  - `libexynoscamera3.so`: `MOD_CAM_INO=42840`, seluruh 4 mapping di `/proc/6456/maps` cocok inode **`42840`** (`PASS`).
  - `audio.primary.exynos2100.so`: `MOD_AUD_INO=27296`, `SYS_AUD_INO=27296`, seluruh 3 mapping di `/proc/8948/maps` cocok inode **`27296`** (`PASS`).
- **Log baseline 60fps (`22:01:16–22:01:20`):** seluruh 5 bind-mount `rc=0`, `camera provider pid=6456`.
- **Log baseline audio (`22:01:16–22:01:25`):** `mount apk rc=0`, `apply_late done`, `boot_apply done rc=0`.

### 6.3 Hasil Per Modul Pasca-Reboot
- **Bug 1 (`coloros_usb_audio_fix` v1.0) — `PASS`:**
  - Log `22:01:20–22:01:22`: kedua XML `rc=0`, `post-fs-data done`.
  - `dumpsys media.audio_policy`: `USB Device Out` (`AUDIO_DEVICE_OUT_USB_DEVICE`), `USB Headset Out` (`AUDIO_DEVICE_OUT_USB_HEADSET`), dan `USB Host Out` (`AUDIO_DEVICE_OUT_USB_ACCESSORY`) **aktif**.
  - `logcat -d`: **0 error** XML parse dan **0** `could not find HW module for device (AUDIO_DEVICE_OUT_USB_HEADSET)`.
- **Bug 3 (`coloros_volume_curve_fix` v1.3, `versionCode=4`) — `PASS`:**
  - Log `22:01:22–22:01:25`: `default_volume_tables.xml rc=0`, `mixer_gains.xml rc=0` (CS35L41 speaker Digital PCM Volume `841` `+3 dB`), `post-fs-data done rc=0`.
  - `dumpsys media.audio_policy` (`AUDIO_STREAM_MUSIC` id:5): `DEVICE_CATEGORY_{HEADSET,SPEAKER,EARPIECE,EXT_MEDIA}` = `(  1, -3600),  ( 15, -2000),  ( 30, -1300),  ( 50,  -750),  (100,     0)`.
- **Bug 5 (`coloros_thermal_uclamp_fix` v1.0) — `PASS`:**
  - `post-fs-data.sh` terbukti otomatis menjalankan `service.sh` pasca-reboot!
  - Log: `[2026-12-20 22:01:35] apply uclamp_min: 1024->0, rt: 1024->128, max: 1024`.
  - Live sysctl: **`uclamp_min=0`, `rt=128`, `max=1024`**; `LOCK_FILE=NONE`.
  - Telemetri idle pasca-boot: `policy0=962000 kHz`, `policy4=728000 kHz`, **`policy7=160000 kHz`**, `devfreq_mif=1014000 kHz`.
  - Suhu `tz0..tz8`: `BIG=66.0°C`, `MID=65.0°C`, `LITTLE=65.0°C`, `G3D=61.0°C`, `ISP=63.0°C`, `NPU=63.0°C`, `CP=64.0°C`, `ac=48.2°C`, `battery=38.2°C` (normal hangat sesaat pasca-boot 77s).

---

## 7. Sesi 22 Desember 2026 — Debloat CN & Screen Recorder Fix v1.0

### 7.1 Debloat CN (30 → 59 paket disabled)
- **Status:** **`APPLIED` (live, reversible, tanpa modul KernelSU)**
- **Baseline:** Sebelum sesi terdapat **30 paket disabled** (Debloat Tier 1) — tercatat di `work/debloat_cn/disabled_before.txt`.
- **Target CN:** 31 paket di `work/debloat_cn/targets.txt`; hasil di `results.txt`: **29 paket `OK`** di-disable via `pm disable-user --user 0`, `com.coloros.lockassistant` **`FAIL`** (sistem menolak, tetap enabled), `com.heytap.htms_sandboxed` **`NOT_FOUND`** (tidak terpasang).
- **Hasil akhir:** **59 paket disabled** (`work/debloat_cn/disabled_after.txt`, juga diarsipkan sebagai `backup/coloros17_final_archive/disabled_packages_final.txt`) — verifikasi `pm list packages -d`.
- **Artefak:** `work/debloat_cn/` (`targets.txt`, `debloat.sh`, `disabled_before.txt`, `disabled_after.txt`, `results.txt`, `rollback_debloat.sh`); mirror skrip di repo `s21plus-coloros17-mods/debloat-cn/`.
- **Rollback:**
  - 29 paket CN: `adb shell "su -mm -c 'sh /data/adb/.../rollback_debloat.sh'"` atau jalankan `work/debloat_cn/rollback_debloat.sh` (isinya `pm enable --user 0 <pkg>` untuk tiap paket).
  - Semua 59 paket: `pm enable --user 0 <pkg>` per baris daftar `disabled_packages_final.txt` / `debloat-cn/rollback_all_disabled.sh`.
  - Verifikasi: `pm list packages -d | wc -l` kembali ke 30 (hanya Tier 1) bila hanya rollback CN.

### 7.2 Screen Recorder Fix v1.0 (`coloros_screenrecord_fix`) — LIVE VERIFIED, BELUM REBOOT
- **Status:** **`FIXED_VERIFIED_LIVE` — `PENDING_REBOOT`**. Modul KernelSU `/data/adb/modules/coloros_screenrecord_fix/` (v1.0, `versionCode=1`) **ENABLED** dan fix terverifikasi live; **modul BELUM diuji pasca-reboot** (sesi 22 Des melarang reboot). Sumber modul: `work/screenrecord/module/`; mirror repo `modules/screenrecord-fix/`.
- **Akar Masalah:** `Settings.System recording_settings_frame_rate=60` (opsi "High/60") memilih `FixedVideoRecorder` (`m6.g` FixedRenderTask: pacer 60 Hz + copy RGBA) → ~61–62 fps, frame unik hanya ~41–62/s. Nilai **`0`** (opsi "Dynamic frame rate") memilih `DynamicVideoRecorder` (VFR, surface VDS langsung ke encoder, `mFrameRate=120`) → 95–119 fps saat scroll.
- **Isi Modul / Perubahan:** `system.prop` + `post-fs-data.sh` → `debug.sf.enable_hwc_vds=false` via `/data/adb/ksu/bin/resetprop`; `service.sh` (late_start setelah `sys.boot_completed` + 5 s) → `settings put system recording_settings_frame_rate 0` lalu menjalankan `watcher.sh` (cek 1×/60 s, re-apply `0` bila app/UI recorder menimpanya; tidak mengganggu rekaman berjalan). Log: `/data/local/tmp/coloros_screenrecord_fix.log`. **Tanpa bind-mount baru** (`SRFIX=0`).
- **Alasan `enable_hwc_vds=false`:** Hardware VDS (`enable_hwc_vds=true` → Exynos repeater/HWC) tidak bisa dipakai di port ini karena userspace client Samsung (`remotedisplay`/WFD) tidak terpasang; memaksa `true` membuat rekaman **0 byte**. `false` memakai jalur GPU RenderEngine yang berfungsi.
- **Verifikasi Live (8× swipe Settings 120 ms; start/stop via QS tile; ffprobe + MAD gray 108×240):**

| Aspek | Sebelum (`frame_rate=60`, Fixed) | Sesudah (`frame_rate=0`, VFR/Dynamic) |
|---|---|---|
| Avg fps seluruh file (6,2–6,4 s) | 61,25 / 61,63 fps | 78,66 / 82,24 / 83,12 fps |
| Median delta frame | 16,0 ms (p95 18,6–18,8) | 8,7–8,9 ms (p95 13,6–16,6) |
| Frame di detik scroll penuh (3 s / 4 s) | 62–63 fps | 95–119 fps |
| Duplikat frame di detik scroll | 11–35% | 11–17% |
| Frame unik (ACTIVE, MAD>0,5) | ~41–62 fps | ~79–107 fps (≈2×) |
| Codec / bitrate / audio | H.264 Baseline L3.1 1080×2400, 13,4–14,2 Mbps, AAC 48 kHz mono | H.264 Baseline L3.1 1080×2400, 11,3–12,2 Mbps, AAC 48 kHz mono |

- Verifikasi live device: `frame_rate=0`, `hwc_vds=false`; smoke test rekaman tersimpan normal (bukan 0 byte). Baseline modul lain utuh (`MOD60=5`, `USB_M=2`, `VOL_M=2`, Audio Fix v1.1 & kamera tidak disentuh).
- **Catatan Jujur / Limitasi:**
  - **Belum diuji pasca-reboot** — `post-fs-data.sh`, `service.sh`, dan `watcher.sh` sudah diuji manual via `sh service.sh`, tetapi boot penuh dengan modul aktif belum diverifikasi.
  - **Limitasi App Drawer (blur):** `backgroundBlurRadius=180` di App Drawer/launcher memicu **35,4% frame duplikat** dan **stall puncak 1,04 detik** saat rekaman; fix ini hanya mengatur frame pacing/setting recorder (Fixed→Dynamic VFR), **tidak menghilangkan beban komposisi blur UI**. Jangan klaim screen recording "mulus sempurna" di App Drawer.
  - On-screen jank bimodal 0,65–15,5% antar run (bukan thermal, bukan prioritas thread); penyebab belum terisolasi. Detail riset: `work/screenrecord/FINAL_REPORT.md` dan repo `docs/SCREEN_RECORDER_RESEARCH.md`.
- **Rollback:** `adb -s <DEVICE_SERIAL> shell "su -mm -c 'sh /data/adb/modules/coloros_screenrecord_fix/rollback_screenrecord_fix.sh'"` (stop watcher, restore `recording_settings_frame_rate=60`, tulis `disable`); tambahkan `--remove` untuk hapus total.
- **Langkah Verifikasi Pasca-Reboot:** `adb reboot` → cek `getprop debug.sf.enable_hwc_vds` = `false`, `settings get system recording_settings_frame_rate` = `0`, log `coloros_screenrecord_fix.log` mencatat `post-fs-data`, `service`, dan `watcher`, baseline mount (`MOD60=5`, `USB_M=2`, `VOL_M=2`) utuh, lalu 1 rekaman uji tersimpan non-zero.

---

## 8. Penutupan Proyek — Restore One UI & Arsip Final

### 8.1 Panduan Restore One UI & Aset Stock
- **Panduan resmi rollback/restore:** [`ROLLBACK_TO_STOCK.md`](https://github.com/billytandi/coloros17-galaxy-s21-plus/blob/main/docs/ROLLBACK_TO_STOCK.md) (repo `coloros17-galaxy-s21-plus/docs/ROLLBACK_TO_STOCK.md`). Mencakup: revert modul KernelSU per-modul (`rollback_*.sh [--remove]` / `disable` + reboot) dan restore penuh ke One UI stock via Odin (Windows) atau `odin4` (Linux) dengan `BL + AP + CP + CSC` untuk **SM-G996B** (jangan pakai file model lain).
- **Aset stock `G996B-root`:** Backup firmware stock `G996BXXUJHZF2` + 13 partisi berada di **lingkungan Linux privat** (tidak dipublikasikan di repo ini) — **bukan** di PC Windows ini. Jangan disalin/dimodifikasi; perlakukan sebagai arsip read-only.
- **Catatan:** Flash firmware stock menghapus data internal & root/KernelSU; backup data pribadi + `efs_backup.tar` dulu. Jangan relock bootloader selama masih ada ROM/kernel kustom.

### 8.2 Arsip Final PC (`backup/coloros17_final_archive/`)
- **Lokasi:** `backup/coloros17_final_archive/` di workspace lokal proyek, dan **asset GitHub Release** [`final-archive-2026-12-23`](https://github.com/billytandi/s21plus-coloros17-mods/releases/tag/final-archive-2026-12-23) (`kernelsu_modules_final.tar.gz` + `sdcard_backup_final.tar.gz`). Arsip mentah tidak di-commit ke git (batas 100 MiB/file & berisi biner OEM); lihat [`backup-manifest/`](../backup-manifest/README.md) untuk manifes, checksum, dan prosedur restore.
- **Isi:**
  - `kernelsu_modules_final.tar.gz` — **244.055.331 byte (~233 MiB)**, tar seluruh `/data/adb/modules/` (7 modul aktif: `coloros_camera_audio_fix`, `coloros_camera_60fps_fix`, `coloros_quickshare_fix`, `coloros_screenrecord_fix`, `coloros_thermal_uclamp_fix`, `coloros_usb_audio_fix`, `coloros_volume_curve_fix`) termasuk `.so`, APK patch, dan script (mode/struktur asli).
  - `sdcard_backup/` — 34 file dari `/sdcard/Documents/backup/` (60fps, thermal, torch tile, USB audio, volume curve).
  - `disabled_packages_final.txt` — daftar **59 paket disabled** (`pm list packages -d`).
  - `SHA256SUMS.txt` — checksum SHA-256 seluruh arsip (31 entri).
- **Dokumen:** `handover.md` dan `HANDOVER_2026-12-20_COMPLETE.md` disamakan 100% identik (hash sama).
- **Status penutupan:** Seluruh target selesai/ditutup — 4K60/1080p60 & audio & volume & thermal terverifikasi pasca-reboot; USB DAC menunggu uji fisik user; Telefoto/EIS ditutup sebagai keterbatasan HAL/SDK; Screen Recorder Fix live-verified (menunggu verifikasi reboot); Debloat CN diterapkan. HP aman untuk di-wipe setelah verifikasi arsip & (opsional) uji reboot Screen Recorder Fix.
