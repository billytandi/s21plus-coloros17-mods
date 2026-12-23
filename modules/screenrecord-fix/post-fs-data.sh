#!/system/bin/sh
# ColorOS 17 Screen Recorder High-FPS Fix - post-fs-data
# Tujuan: pastikan SurfaceFlinger memakai jalur VDS GPU (rekaman tersimpan, bukan 0 byte).
MODDIR=${0%/*}
LOG=/data/local/tmp/coloros_screenrecord_fix.log

{
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] post-fs-data start pid=$$ moddir=$MODDIR"
  if [ -x /data/adb/ksu/bin/resetprop ]; then
    /data/adb/ksu/bin/resetprop debug.sf.enable_hwc_vds false
  else
    setprop debug.sf.enable_hwc_vds false
  fi
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] debug.sf.enable_hwc_vds=$(getprop debug.sf.enable_hwc_vds)"
} >> "$LOG" 2>&1
exit 0
