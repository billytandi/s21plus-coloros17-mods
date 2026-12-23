# Target B1 Fase 1 — Investigasi Batas Video 4K 60fps (Camera ID 0 / rear_main)

> **Catatan publikasi:** Dokumen riset asli dari workspace lab; penyebutan path `work/...` merujuk arsip dump lokal yang tidak dipublikasikan. Biner OEM (`.apk`/`.so`) tidak didistribusikan.

Device: SM-G996B (<DEVICE_SERIAL>), ColorOS 17.0.1 (PJZ110_17.0.1.202 CN01). Mode: READ-ONLY (tidak ada perubahan sistem/mount).

## 1. dumpsys media.camera — Camera 0 (static, HAL device@3.5/legacy/0)
- `android.control.aeAvailableTargetFpsRanges`: [15 15][15 20][20 20][24 24][8 30][10 30][15 30][30 30] -> **maks 30fps** (tidak ada range berisi 60).
- `android.scaler.availableMinFrameDurations`:
  - fmt34 3840x2160 = **33331760 ns (30fps)**
  - fmt35 3840x2160 = 33331760 ns; fmt33 3840x2160 = 33331760 ns
  - fmt34 1920x1080 = 16665880 ns (60fps); fmt34 2400x1080 = 16665880 ns
  - Tidak ada 16666666 ns untuk 3840x2160.
- `android.scaler.availableStreamConfigurations`: 3840x2160 tersedia OUTPUT untuk fmt 34/35/33; tidak ada entri 60fps di metadata standar.
- `android.control.availableHighSpeedVideoConfigurations`: hanya s/d 1080p240 / 720p240; tidak ada 3840x2160.
- `android.control.availableVideoStabilizationModes`: [0] (OFF only).
- Vendor tag:
  - `samsung.android.control.effectAeAvailableTargetFpsRanges`: [10 30][24 60] (indikasi 60fps ada di jalur vendor).
  - `samsung.android.scaler.availableVideoConfigurations` (80040002): entri pertama `[3840 2160 60 60]` -> vendor tag MENGIKLAM 4K@60 tersedia.
  - `samsung.android.scaler.availableHighSpeedVideoConfigurations`: s/d 1080p240.
- Tidak ada vendor key 4k60/60fps/video60 di blok Camera 0 selain di atas.

Kesimpulan metadata standar: Camera2 public static metadata mengunci 4K (3840x2160) di 30fps (AE max 30, minFrameDuration 33.33 ms). Vendor tag Samsung menyatakan 3840x2160@60 ada.

## 2. Config device
- `/vendor/etc/media_profiles_V1_0.xml` (32.792 B): CamcorderProfiles cameraId="0" quality 2160p & timelapse2160p -> width 3840 height 2160 **frameRate="30"**, duration 30, bitrate 48 Mbps. VideoEncoderCap hevc/h264 maxFrameWidth 3840 maxFrameHeight 2160 maxFrameRate 60 (encoder mampu 60, profil legacy dibatasi 30).
- `/product/framework/coloros-camera-donor/etc/camera/config/` & `/odm/etc/camera/config/` (5 file tersimpan di folder ini):
  - `camera_unit_config`: "rear_main" ada di mode_type_map untuk video_mode dll; `feature_operation_mode.video_mode.fps`: video_60fps="8021"; `video_mode_featureTable.rear_main."fps/video_60fps"` = ["0","0","0","0","1","0","1","0","0","0","0","1","0","0"] (aktif sebagian); `mode_type_feature_max_video_size.video_mode.rear_main.default` = ["1920X1080","1920X1080"]; support_default_video_sizes memuat 3840X2160. Literal "4k60"/"4K60" tidak ada.
  - `camera_unit_feature_config.protobuf`: hanya `com.oplus.feature.video.eis.support`, `.3hdr.support`, `.super.eis.support`, `.super.eis.wide.support`; **`com.oplus.feature.video.4k.60fps.support` = 0 kemunculan**. Ada string `[video_30fps,video_60fps]`, `video_size_4kuhd`.
  - `oplus_camera_config`: biner ter-obfuscate, tidak ada string ASCII/UTF-16 4k60/60fps.

## 3. APK / SDK
- `work/telefoto_c2/sdk_x/classes.dex` (SDK OplusCamera) & `adapter_x/classes.dex` memuat key feature & token: `com.oplus.feature.video.4k.60fps.support`, `com.oplus.feature.video.4k.120fps.support`, `com.oplus.feature.video.1080p.60fps.support`, `com.oplus.feature.video.front.4k.60fps.support`, `com.oplus.feature.video.4k60fps.ultrawide.support`, `is4k60fps`, `is1080p60fps`, `video_60fps`, `video_960fps` (bukan toggle UI; gate fitur yang di-query dari feature config). String `M30s: rear 4K60 not supported` adalah kode device-specific Samsung M30s, tidak relevan untuk SM-G996B.
- OplusCamera.apk (173 MB) memuat key `com.oplus.feature.video.4k.60fps.support`, tapi key tsb TIDAK ada di protobuf config perangkat.

## 4. Status Audio Fix v1.1 (su -mm mountinfo) — 3 mount aktif, tidak diubah
- `audio.primary.exynos2100.so` -> /vendor/lib/hw/audio.primary.exynos2100.so
- `OplusCamera_patched.apk` -> /my_product/app/OplusCamera/OplusCamera.apk
- `liboplusmediaplayerservice.so` -> /system_ext/lib/liboplusmediaplayerservice.so
Modul `/data/adb/modules/coloros_camera_audio_fix/` utuh.

## Kesimpulan Fase 1
HAL ID 0 **tidak mengekspos 4K 60fps lewat metadata Camera2 standar**: bottleneck utama di HAL/sensor-mode exposure (aeAvailableTargetFpsRanges maks 30; availableMinFrameDurations 3840x2160 = 33.33 ms). Namun hardware/vendor path mengisyaratkan dukungan (`samsung.android.scaler.availableVideoConfigurations` [3840 2160 60 60], effectAe [24 60]). Gate sekunder: config `camera_unit_feature_config.protobuf` tidak memuat key `com.oplus.feature.video.4k.60fps.support`, dan `media_profiles_V1_0.xml` 2160p=30fps (legacy Camera1).

## Artefak
- dumpsys_media_camera.txt (4213 baris, dari device saat ini)
- media_profiles_V1_0.xml, camera_unit_config, camera_unit_feature_config.protobuf, oplus_camera_config
- collect1.sh..collect4.sh, finalize.sh
