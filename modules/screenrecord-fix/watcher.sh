#!/system/bin/sh
# Watcher: pastikan recording_settings_frame_rate tetap 0 (Dynamic frame rate).
MODDIR=${0%/*}
LOG=/data/local/tmp/coloros_screenrecord_fix.log

echo $$ > "$MODDIR/watcher.pid"
while [ ! -f "$MODDIR/disable" ]; do
  sleep 60
  [ -f "$MODDIR/disable" ] && break
  cur=$(settings get system recording_settings_frame_rate 2>/dev/null)
  if [ -n "$cur" ] && [ "$cur" != "0" ] && [ "$cur" != "null" ]; then
    settings put system recording_settings_frame_rate 0
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] watcher re-apply frame_rate: $cur -> $(settings get system recording_settings_frame_rate 2>/dev/null)" >> "$LOG" 2>&1
  fi
done
rm -f "$MODDIR/watcher.pid"
exit 0
