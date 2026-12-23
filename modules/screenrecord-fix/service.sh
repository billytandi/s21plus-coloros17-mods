#!/system/bin/sh
# ColorOS 17 Screen Recorder High-FPS Fix - late_start service
# Menerapkan recording_settings_frame_rate=0 (opsi "Dynamic frame rate" di app recorder).
# Nilai 0 -> DynamicVideoRecorder (VFR, surface VDS langsung ke encoder, 108-120 fps saat scroll).
# Nilai 60 -> FixedVideoRecorder (pacer 60 Hz + copy RGBA, ~62 fps, frame unik separuh).
MODDIR=${0%/*}
LOG=/data/local/tmp/coloros_screenrecord_fix.log

{
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] service start pid=$$ moddir=$MODDIR"

  n=0
  while [ "$(getprop sys.boot_completed)" != "1" ] && [ "$n" -lt 90 ]; do
    sleep 2
    n=$((n + 1))
  done
  sleep 5

  if [ "$(getprop debug.sf.enable_hwc_vds)" != "false" ]; then
    if [ -x /data/adb/ksu/bin/resetprop ]; then
      /data/adb/ksu/bin/resetprop debug.sf.enable_hwc_vds false
    else
      setprop debug.sf.enable_hwc_vds false
    fi
  fi

  before=$(settings get system recording_settings_frame_rate 2>/dev/null)
  [ "$before" = "0" ] || settings put system recording_settings_frame_rate 0
  after=$(settings get system recording_settings_frame_rate 2>/dev/null)
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] frame_rate: $before -> $after | hwc_vds=$(getprop debug.sf.enable_hwc_vds)"

  # Watcher ringan: jaga setting tetap 0 bila app/UI recorder menimpanya (cek 1x/menit).
  # Perubahan setting tidak memengaruhi rekaman yang sedang berjalan (nilai dibaca saat start).
  if [ -f "$MODDIR/watcher.pid" ] && kill -0 "$(cat "$MODDIR/watcher.pid" 2>/dev/null)" 2>/dev/null; then
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] watcher already running pid=$(cat "$MODDIR/watcher.pid" 2>/dev/null)"
  else
    chmod 755 "$MODDIR/watcher.sh" 2>/dev/null
    nohup "$MODDIR/watcher.sh" >/dev/null 2>&1 &
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] watcher started pid=$!"
  fi
} >> "$LOG" 2>&1

exit 0
