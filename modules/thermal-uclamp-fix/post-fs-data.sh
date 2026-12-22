#!/system/bin/sh
MODDIR=${0%/*}
LOCK=/data/local/tmp/.uclamp_fix_running

# Hormati status disable saat rollback
[ -f "$MODDIR/disable" ] && exit 0

# Guard lock agar tidak double-run jika sudah berjalan
if [ -f "$LOCK" ]; then
  OLD_PID=$(cat "$LOCK" 2>/dev/null)
  if [ -n "$OLD_PID" ] && kill -0 "$OLD_PID" 2>/dev/null; then
    exit 0
  fi
fi

# Jalankan service.sh non-blocking di background agar ksud post-fs-data tidak tertahan
sh -c '
  LOCK="$1"
  MODDIR="$2"
  echo $$ > "$LOCK"
  trap "rm -f \"$LOCK\"" EXIT
  sh "$MODDIR/service.sh"
' _ "$LOCK" "$MODDIR" >/dev/null 2>&1 &
exit 0
