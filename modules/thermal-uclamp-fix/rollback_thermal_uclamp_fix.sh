#!/system/bin/sh
MODDIR=/data/adb/modules/coloros_thermal_uclamp_fix
LOG=/data/local/tmp/coloros_thermal_uclamp_fix.log

echo "=== ROLLBACK coloros_thermal_uclamp_fix ==="
[ -w /proc/sys/kernel/sched_util_clamp_min ] && echo 1024 > /proc/sys/kernel/sched_util_clamp_min
[ -w /proc/sys/kernel/sched_util_clamp_min_rt_default ] && echo 1024 > /proc/sys/kernel/sched_util_clamp_min_rt_default

if [ "$1" = "--remove" ]; then
  rm -rf "$MODDIR"
  echo "Modul dihapus: $MODDIR"
elif [ -d "$MODDIR" ]; then
  touch "$MODDIR/disable"
  echo "Modul dinonaktifkan: $MODDIR/disable"
fi

echo "uclamp_min=$(cat /proc/sys/kernel/sched_util_clamp_min 2>/dev/null) rt=$(cat /proc/sys/kernel/sched_util_clamp_min_rt_default 2>/dev/null) max=$(cat /proc/sys/kernel/sched_util_clamp_max 2>/dev/null)"
echo "[$(date '+%Y-%m-%d %H:%M:%S')] rollback executed (mode=${1:-disable})" >> "$LOG"
