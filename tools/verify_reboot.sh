#!/system/bin/sh
echo "=== UPTIME ==="
cat /proc/uptime

echo "=== MOUNTS ==="
echo "MOD60=$(grep -c 'coloros_camera_60fps_fix' /proc/self/mountinfo)"
echo "AUDIO=$(grep -c 'coloros_camera_audio_fix' /proc/self/mountinfo)"
echo "USB_M=$(grep -c 'coloros_usb_audio_fix' /proc/self/mountinfo)"
echo "VOL_M=$(grep -c 'coloros_volume_curve_fix' /proc/self/mountinfo)"
for f in /vendor/etc/audio_policy_configuration.xml /vendor/etc/usb_audio_policy_configuration.xml /vendor/etc/default_volume_tables.xml /vendor/etc/mixer_gains.xml; do
  echo "CNT $f: $(grep -c " $f " /proc/self/mountinfo)"
done

echo "=== INODES ==="
MOD_CAM="/data/adb/modules/coloros_camera_60fps_fix/files/libexynoscamera3.so"
echo "MOD_CAM_INO=$(stat -c '%i' "$MOD_CAM" 2>/dev/null || ls -i "$MOD_CAM" 2>/dev/null | awk '{print $1}')"
CAM_PID=$(pidof vendor.samsung.hardware.camera.provider@4.0-service_64)
if [ -n "$CAM_PID" ]; then
  echo "CAM_MAPS:"
  grep "libexynoscamera3.so" "/proc/$CAM_PID/maps" 2>/dev/null | head -n 5
else
  echo "CAM_PID=EMPTY"
fi
MOD_AUD="/data/adb/modules/coloros_camera_audio_fix/audio.primary.exynos2100.so"
AUD_HAL_PID=$(pidof android.hardware.audio.service)
echo "MOD_AUD_INO=$(stat -c '%i' "$MOD_AUD" 2>/dev/null || ls -i "$MOD_AUD" 2>/dev/null | awk '{print $1}')"
echo "SYS_AUD_INO=$(stat -c '%i' /vendor/lib/hw/audio.primary.exynos2100.so 2>/dev/null || ls -i /vendor/lib/hw/audio.primary.exynos2100.so 2>/dev/null | awk '{print $1}')"
[ -n "$AUD_HAL_PID" ] && grep "audio.primary.exynos2100.so" "/proc/$AUD_HAL_PID/maps" 2>/dev/null | head -n 3

echo "=== PIDS_CHECK_1 ==="
for p in audioserver android.hardware.audio.service vendor.samsung.hardware.camera.provider@4.0-service_64 system_server surfaceflinger; do
  echo "$p=$(pidof $p)"
done
sleep 3
echo "=== PIDS_CHECK_2 ==="
for p in audioserver android.hardware.audio.service vendor.samsung.hardware.camera.provider@4.0-service_64 system_server surfaceflinger; do
  echo "$p=$(pidof $p)"
done

echo "=== BUG1_USB_POLICY ==="
dumpsys media.audio_policy | grep -E "USB Device Out|USB Headset Out|USB Host Out|AUDIO_DEVICE_OUT_USB_DEVICE|AUDIO_DEVICE_OUT_USB_HEADSET|AUDIO_DEVICE_OUT_USB_ACCESSORY" | head -n 12
echo "BUG1_LOGCAT_ERRS:"
logcat -d 2>/dev/null | grep -iE "could not find HW module.*USB_HEADSET|audio_policy.*parse.*error|xmlParse.*error" | head -n 8
echo "BUG1_LOG:"
tail -n 12 /data/local/tmp/coloros_usb_audio_fix.log 2>/dev/null || echo "NO_LOG"

echo "=== BUG3_VOLUME_CURVE ==="
dumpsys media.audio_policy | grep -A 11 "STREAM_MUSIC (id: 5)" | head -n 12
echo "BUG3_LOG:"
tail -n 12 /data/local/tmp/coloros_volume_curve_fix.log 2>/dev/null || echo "NO_LOG"

echo "=== BUG5_UCLAMP_THERMAL ==="
echo "uclamp_min=$(cat /proc/sys/kernel/sched_util_clamp_min) rt=$(cat /proc/sys/kernel/sched_util_clamp_min_rt_default) max=$(cat /proc/sys/kernel/sched_util_clamp_max)"
for p in policy0 policy4 policy7; do
  echo "$p=$(cat /sys/devices/system/cpu/cpufreq/$p/scaling_cur_freq 2>/dev/null)"
done
echo "devfreq_mif=$(cat /sys/class/devfreq/17000010.devfreq_mif/cur_freq 2>/dev/null)"
for z in 0 1 2 3 4 5 6 7 8; do
  td="/sys/class/thermal/thermal_zone$z"
  [ -d "$td" ] && echo "tz$z($(cat $td/type 2>/dev/null))=$(cat $td/temp 2>/dev/null)"
done
echo "LOCK_FILE=$(ls -la /data/local/tmp/.uclamp_fix_running 2>/dev/null || echo NONE)"
echo "BUG5_LOG:"
tail -n 12 /data/local/tmp/coloros_thermal_uclamp_fix.log 2>/dev/null || echo "NO_LOG"

echo "=== BASELINE_60FPS_LOG ==="
tail -n 12 /data/local/tmp/coloros_camera_60fps_fix.log 2>/dev/null || echo "NO_LOG"
echo "=== BASELINE_AUDIO_LOG ==="
tail -n 8 /data/local/tmp/coloros_camera_audio_fix.log 2>/dev/null || echo "NO_LOG"
