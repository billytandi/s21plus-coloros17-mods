# FASE 1 — Read-Only Analysis: Bug 1 (Type-C AUX ke audio mobil tidak keluar)

> **Catatan publikasi:** Dokumen riset asli dari workspace lab; penyebutan path `work/...` merujuk arsip dump lokal yang tidak dipublikasikan. Biner OEM (`.apk`/`.so`) tidak didistribusikan.

Device: SM-G996B / t2s (Exynos 2100), ColorOS 17.0.1 (Android 17, port OnePlus 13) + KernelSU Next, serial `<DEVICE_SERIAL>`.
Mode: READ-ONLY (tidak ada file/mount/setting yang diubah). MOD60=5, AUDIO=3 utuh.
Semua dump mentah ada di folder ini (`work/bug1_usb_aux/`).

---

## 0. Kesimpulan Eksekutif

**Akar masalah ganda (dua lapis, keduanya terverifikasi):**

| Lapis | Temuan | Status |
|---|---|---|
| **A. Audio Policy (konfigurasi ROM)** | `/vendor/etc/audio_policy_configuration.xml` **yang aktif tidak mendeklarasikan USB audio sama sekali** — tidak ada `<xi:include href="usb_audio_policy_configuration.xml"/>`, tidak ada module `usb`, tidak ada `devicePort` USB. File `_base` (referensi) punya semuanya, tapi tidak dipakai. | **TERBUKTI — penyebab langsung semua jalur USB audio gagal** |
| **B. Deteksi accessory Type-C** | Tidak ada event Type-C/AUDIO-accessory di log; port saat ini hanya `attached_dev=USB` (mode charger/ADB). Jalur analog passive murni bergantung pada deteksi `AUDIO` accessory oleh CCIC `max77705` + userspace ColorOS — belum ada bukti di ROM ini jalur itu ditangani. | **BUTUH UJI FISIK (Fase 2)** |

Karena `AudioPolicyManager` tidak punya module/port USB, **semua** device USB audio (DAC digital **maupun** adapter yang terdeteksi sebagai USB headset) akan ditolak: `APM::HwModule: could not find HW module for device (AUDIO_DEVICE_OUT_USB_HEADSET,04000000)`. Audio otomatis tetap di Speaker.

---

## 1. Status OTG ColorOS vs DAC Type-C

- `getprop persist.sys.oplus.otg_support` → **kosong/tidak di-set** (tidak ada prop OTG sama sekali; `getprop | grep -Ei 'otg|typec|ccic'` kosong).
- Tidak ada key setting OTG di `settings list global/secure/system` (hanya `usb_mass_storage_enabled=1`, `analogHeadset=0`, `audio_device_route=0`).
- `usb_audio_automatic_routing_disabled` → **tidak di-set (default = routing otomatis aktif)**. Jadi **bukan** ini yang memblokir.
- `dumpsys usb`: `host_manager num_connects=0`, `audio_accessory_connected=false`, `host_connected=false`, `data_role=device`, `power_role=sink`, `current_mode=ufp`, `alsa_manager={cards_parser=-1}`.
- `sys.oplus.usb.service_data_role=0`, `sys.usb.state=adb`.

**Kesimpulan:** OTG setting **tidak terbukti memblokir** — ColorOS di port ini memang tidak punya layer setting OTG Oplus yang aktif (prop & key tidak ada). Untuk **DAC digital/USB audio**, HP perlu naik ke **host/OTG role**; saat uji sekarang role terkunci `ufp/device` karena tercolok ke PC (ADB). GTK: perlu uji tanpa koneksi PC + pastikan host mode aktif.

## 2. `usb_audio_policy_configuration.xml` — ter-include atau tidak?

- File `/vendor/etc/usb_audio_policy_configuration.xml` **ADA** (1451 byte), isinya minimal: hanya `<module name="usb" halVersion="2.0">` dengan `mixPort "usb_accessory output"` dan `devicePort tagName="USB Host Out" type="AUDIO_DEVICE_OUT_USB_ACCESSORY"`, 44.1 kHz stereo. **Tidak** ada `USB_DEVICE_OUT`/`USB_HEADSET`.
- **Penghubung kritis:** `/vendor/etc/audio_policy_configuration.xml` (file **AKTIF**) baris include-nya hanya:
  - `r_submix_audio_policy_configuration.xml`
  - `audio_policy_volumes.xml`
  - `default_volume_tables.xml`
  → **`usb_audio_policy_configuration.xml` TIDAK di-include.**
- Bandingkan `audio_policy_configuration_base.xml` (referensi, tidak dimuat): punya `devicePort tagName="USB Device Out" type="AUDIO_DEVICE_OUT_USB_DEVICE"` (L179), `"USB Headset Out" type="AUDIO_DEVICE_OUT_USB_HEADSET"` (L180), `USB Device In`/`USB Headset In` (L215/217), routes USB (L234–236) dan **`<xi:include href="usb_audio_policy_configuration.xml"/>` (L260)** → persis yang hilang di file aktif.
- `dumpsys audio` (185 KB) **nol** kemunculan string `USB`; daftar output device active hanya `speaker(2)`/`earpiece(1)`.
- Bukti log: `W APM::HwModule: could not find HW module for device (AUDIO_DEVICE_OUT_USB_HEADSET,04000000)` (2× saat boot, `logcat_usb_audio.txt`).
- Tidak ada override di `/odm/etc`, `/my_product/etc`, `/system_ext/etc` (find hanya menemukan 2 file di `/vendor/etc`).
- Catatan format: file aktif ber-spasi ganda antar baris (khas hasil generate/reformat tooling port), berbeda dari `_base` — indikasi file aktif memang hasil "diet" porting OnePlus.

## 3. Dukungan Hardware S21+ (Exynos 2100) & Kernel/HAL

**Yang ADA dan sehat (bukan biang masalah):**
- Kernel module ter-load: `snd_usb_audio`, `usb_typec_manager`, `pdic_max77705`, `max77705_charger`, `dwc3` (host), `snd_soc_samsung_abox`, `exynos_usb_audio_offloading`.
- Driver bus: `snd-usb-audio`, `usb-storage`, `usbhid`, `hub`, `uvcvideo`, dll. Root hub `usb1` terdaftar, tidak ada device terpasang saat dump.
- HAL USB ada: `/vendor/lib/hw/audio.usb.default.so` (14.7 KB, "USB audio HW HAL", membaca card profile via `profile_*`) dan `/vendor/lib64/hw/audio.usb.default.so` (25 KB).
- HAL primary (Samsung, patched AUDIO=3): punya simbol & mixer path USB headset lengkap — `is_usb_out_device`, `is_usb_connected`, `usb-headset`, `speaker-usb-headset`, `usb-full-mic`, `USB_Profiling_enabled_usb_headset`. **Jadi HAL siap; yang hilang hanya deklarasi di policy.**
- `mixer_usb_default.xml`, `mixer_usb_gray.xml`, `mixer_usb_white.xml` ada di `/vendor/etc`.
- Service: `vendor.usb-hal-1-3`, `vendor.audio-hal`, `audioserver` running; USB HAL bin `android.hardware.usb@1.3-service.coral`.

**Deteksi Type-C:**
- Tidak ada `/sys/class/typec` (normal untuk Samsung; pakai `/sys/class/sec/*`).
- `usb_typec_manager` (Samsung) + CCIC `max77705` aktif (chip_name=max77705, cur_version=65.00, cc_pin_status=1, rid=7, sbu_adc=10 10).
- `/sys/class/sec/switch/attached_dev = USB`, `usb_state = USB_STATE_CONFIGURED` (karena tersambung PC untuk ADB).
- `/sys/class/extcon/extcon0` = displayport (DP=0), `extcon` tidak dipakai untuk USB/headset.
- dmesg: `pdic_max77705: USBC1:0x27 CC0:0x51 CC1:0x9 attached_dev:1`, `sec_bat_monitor_work: Cable(USB, USB, 1, 0)`, `max77705_chg: otg_on(0)` → **tidak ada event OTG/AUDIO accessory** selama window log.
- **Analogi/analog passive:** adapter AUX Type-C passive (Ra/Rd di CC) harus terdeteksi CCIC sebagai accessory ANALOG (Samsung `attached_dev=AUDIO` atau sejenis), lalu di-route sebagai Wired Headset (kodek). Belum ada bukti jalur ini hidup di ROM ColorOS 17 port ini — dan secara hardware S21+ (tanpa DAC di dalam) bergantung pada switch analog SoC + dukungan driver/userspace. **Wajib diuji di Fase 2** dengan menancapkan adapter & membaca `attached_dev`/log event.

## 4. `audio.usb.default.so` / UsbAlsaManager / AudioDeviceBroker / SELinux / Mixer

- `UsbAlsaManager`, `UsbHostManager`, `AudioDeviceBroker`: **0 event** di logcat untuk USB audio.
- `alsa_manager cards_parser=-1` di dumpsys usb → tidak pernah ada card ALSA USB yang di-parse (konsisten dengan `/proc/asound/cards` hanya 3 card internal: abox).
- `audio.usb.default.so` tidak pernah di-load / dlopen; tidak ada error `dlopen fail` atau crash audioserver.
- SELinux: satu `avc: denied {open} binder:638_5` tanpa target/path (terpotong, tidak terbukti terkait USB) — **tidak ada bukti SELinux blocker**.
- Mixer: tidak ada error mixer terkait USB; `mixer_usb_default.xml` valid untuk card USB bila nanti terdeteksi.
- `ro.oplus.audio.support.ocar=1`, `audio.primary.exynos2100` patched module ter-mount di `/vendor/lib/hw/audio.primary.exynos2100.so` (terlihat di mountinfo audioserver) — **utuh, jangan disentuh**.

## 5. Bukti Kunci (path + kutipan singkat)

- `/vendor/etc/audio_policy_configuration.xml` L15 `module name="primary" halVersion="3.0"`, L241 `module name="a2dpsink"`, L285 `<xi:include href="r_submix_audio_policy_configuration.xml"/>` — **tanpa include usb, tanpa USB devicePort**.
- `/vendor/etc/audio_policy_configuration_base.xml` L179-180 `USB Device Out`/`USB Headset Out`, L260 `<xi:include href="usb_audio_policy_configuration.xml"/>`.
- `/vendor/etc/usb_audio_policy_configuration.xml` — hanya `USB Host Out` (`AUDIO_DEVICE_OUT_USB_ACCESSORY`, 44.1 kHz).
- `logcat_usb_audio.txt`: `W APM::HwModule: could not find HW module for device (AUDIO_DEVICE_OUT_USB_HEADSET,04000000)`.
- `dumpsys_usb.txt`: `alsa_manager={ cards_parser=-1 }`, `audio_accessory_connected=false`, `num_connects=0`, `current_mode=ufp`.
- `dmesg_usb_typec.txt`: `max77705_chg: otg_on(0)`, `Cable(USB, USB, 1, 0)`, tanpa `attached_dev=AUDIO`.
- `props_usb_audio.txt` / `settings_usb_otg.txt`: `persist.sys.oplus.otg_support` kosong; `usb_audio_automatic_routing_disabled` kosong; `analogHeadset=0`.

## 6. Klasifikasi Potensi Fix

| # | Perbaikan | Target | Risiko | Reversibilitas | Prioritas |
|---|---|---|---|---|---|
| F1 | Tambah `<xi:include href="usb_audio_policy_configuration.xml"/>` + deklarasi `devicePort` USB (Device Out/Headset Out/In) + routes dari `_base` ke `/vendor/etc/audio_policy_configuration.xml` | Digital DAC / USB headset | Rendah (file config saja, tidak menyentuh HAL/AUDIO=3) | Tinggi (bind-mount / hapus mount / disable module) | **1 (utama)** |
| F2 | Perluas `/vendor/etc/usb_audio_policy_configuration.xml` dengan module `usb` penuh (USB Device Out/Headset Out, dynamic profile, 48 kHz) mengikuti AOSP/Samsung | DAC 48 kHz stereo | Rendah | Tinggi | 2 |
| F3 | Uji deteksi analog passive: tancapkan adapter AUX, baca `/sys/class/sec/switch/attached_dev`, `logcat`, `dmesg`, `dumpsys audio` | AUX analog passive | Nol (baca saja) | — | **1 (diagnostik)** |
| F4 | Verifikasi OTG host mode saat adapter di HP (tanpa PC): `dumpsys usb` role, `sys.usb.state`, `lsusb`/`/sys/bus/usb/devices` | DAC berbasis host | Nol (baca saja) | — | 1 (diagnostik) |
| F5 | PILIHAN TERAKHIR jika analog passive dikonfirmasi tidak didukung kernel/ROM: rekomendasikan adapter DAC aktif (hardware) | — | — | — | 3 |

**Bukan kandidat / dilarang:** memodifikasi `/vendor/lib/hw/audio.primary.exynos2100.so` (patched module AUDIO=3), `liboplusmediaplayerservice.so`, `OplusCamera_patched.apk`, atau partisi mentah `/vendor`/`/odm`.

## 7. Rencana Fase 2 (Aman & Reversibel, setelah izin menulis)

1. **Uji fisik dulu (read-only):** cabut koneksi PC (atau pakai charger), tancapkan Type-C AUX → baca `attached_dev`, `dmesg`, `logcat`, `dumpsys usb/audio`. Simpan bukti. Ini menentukan apakah kasus user = DAC digital (perlu host+policy) atau analog passive (CCIC AUDIO accessory).
2. **Live-test F1 via `su -mm`:**
   - Siapkan file policy hasil gabungan di `/data/adb/modules/coloros_usb_audio_fix/` (bukan `/data/local/tmp/`), `chmod 444` + `chcon` sesuai konteks `/vendor/etc`.
   - `mount --bind` ke `/vendor/etc/audio_policy_configuration.xml` dan ke `/vendor/etc/usb_audio_policy_configuration.xml` (versi lengkap F2).
   - Restart audioserver / `killall audioserver` (atau reboot) lalu verifikasi `dumpsys audio` memuat USB devicePort, `logcat` tidak lagi `could not find HW module`.
3. **Verifikasi objektif:** plug DAC → `dumpsys audio` menunjukkan output USB bukan speaker; putar audio, `logcat` routing; untuk analog, cek `Wired Headset`.
4. **Jika live-test sukses:** bungkus jadi modul KernelSU `coloros_usb_audio_fix` (post-fs-data bind mount), uji `adb reboot`, verifikasi pasca-reboot. Baseline dicek: MOD60=5 tidak berubah, `audio.primary.exynos2100.so` AUDIO=3 tetap ter-mount, audio 48 kHz stereo tetap aman.
5. **Rollback:** `umount /vendor/etc/audio_policy_configuration.xml` (dan usb file), atau `touch /data/adb/modules/coloros_usb_audio_fix/disable` + reboot, atau hapus module dir.

## 8. Keadaan Baseline (terverifikasi read-only)

- Modul KernelSU: `coloros_camera_60fps_fix`, `coloros_camera_audio_fix`, `coloros_quickshare_fix` (3 modul; MOD60=5 utuh).
- Mount audio aktif di namespace audioserver: `coloros_camera_audio_fix/audio.primary.exynos2100.so` → `/vendor/lib/hw/audio.primary.exynos2100.so`; `liboplusmediaplayerservice.so`; `OplusCamera_patched.apk`. AUDIO=3 utuh, tidak disentuh.

File artefak: `dumpsys_audio.txt`, `dumpsys_usb.txt`, `audio_xml_inventory.txt`, `props_usb_audio.txt`, `settings_usb_otg.txt`, `kernel_alsa_typec.txt`, `logcat_usb_audio.txt`, `dmesg_usb_typec.txt`, `device_state.txt`, `typec_ccic_sec.txt`, `hal_strings_otg.txt`, `hal_usb_details.txt`, file XML tersalin, `collect1..7.sh`.
