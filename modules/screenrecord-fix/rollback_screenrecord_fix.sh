#!/system/bin/sh
# Rollback ColorOS 17 Screen Recorder High-FPS Fix
# Usage:
#   su -mm -c "sh /data/adb/modules/coloros_screenrecord_fix/rollback_screenrecord_fix.sh"            # disable module + restore setting asli (60)
#   su -mm -c "sh /data/adb/modules/coloros_screenrecord_fix/rollback_screenrecord_fix.sh --remove"   # hapus modul total
MODDIR=/data/adb/modules/coloros_screenrecord_fix
REMOVE=0
[ "$1" = "--remove" ] && REMOVE=1

echo "[$(date)] rollback start remove=$REMOVE"

# Hentikan watcher milik modul
if [ -f "$MODDIR/watcher.pid" ]; then
  WPID=$(cat "$MODDIR/watcher.pid" 2>/dev/null)
  if [ -n "$WPID" ] && [ -d "/proc/$WPID" ] && grep -q watcher.sh "/proc/$WPID/cmdline" 2>/dev/null; then
    kill "$WPID" 2>/dev/null && echo "watcher killed pid=$WPID"
  fi
  rm -f "$MODDIR/watcher.pid"
fi

# Kembalikan nilai asli device (sebelum fix): 60 fps fixed
settings put system recording_settings_frame_rate 60
echo "recording_settings_frame_rate=$(settings get system recording_settings_frame_rate)"

# Prop non-persisten; nilai default boot adalah false. Tidak perlu restart SurfaceFlinger.
echo "debug.sf.enable_hwc_vds=$(getprop debug.sf.enable_hwc_vds) (default boot=false)"

if [ "$REMOVE" = "1" ]; then
  rm -rf "$MODDIR"
  echo "Module removed: $MODDIR"
else
  touch "$MODDIR/disable"
  echo "Module disabled: $MODDIR/disable"
fi

echo "--- mountinfo baseline (tidak boleh berubah) ---"
echo "MOD60=$(grep -c coloros_camera_60fps_fix /proc/self/mountinfo)"
echo "AUDIO=$(grep -c coloros_camera_audio_fix /proc/self/mountinfo)"
echo "USB_M=$(grep -c coloros_usb_audio_fix /proc/self/mountinfo)"
echo "VOL_M=$(grep -c coloros_volume_curve_fix /proc/self/mountinfo)"
echo "UCLAMP=$(test -d /data/adb/modules/coloros_thermal_uclamp_fix && echo present || echo missing)"
echo "[$(date)] rollback done"
exit 0
