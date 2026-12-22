#!/system/bin/sh
MODDIR=${0%/*}
LOG=/data/local/tmp/coloros_thermal_uclamp_fix.log

# Tunggu boot selesai + jeda aman agar tidak tertimpa init
i=0
while [ "$(getprop sys.boot_completed)" != "1" ] && [ "$i" -lt 60 ]; do
  sleep 2
  i=$((i + 1))
done
sleep 10

BEFORE_MIN=$(cat /proc/sys/kernel/sched_util_clamp_min 2>/dev/null)
BEFORE_RT=$(cat /proc/sys/kernel/sched_util_clamp_min_rt_default 2>/dev/null)

# Normalisasi uclamp global (JANGAN ubah sched_util_clamp_max atau trip point thermal)
[ -w /proc/sys/kernel/sched_util_clamp_min ] && echo 0 > /proc/sys/kernel/sched_util_clamp_min
[ -w /proc/sys/kernel/sched_util_clamp_min_rt_default ] && echo 128 > /proc/sys/kernel/sched_util_clamp_min_rt_default

# Normalkan cgroup cpu.uclamp.min hanya jika ada yang nyangkut >= 90%
CGROUP_FIXED=""
for f in /dev/cpuctl/*/cpu.uclamp.min; do
  [ -f "$f" ] || continue
  v=$(cat "$f" 2>/dev/null)
  case "$v" in
    9[0-9]*|100*)
      echo 0 > "$f" 2>/dev/null && CGROUP_FIXED="$CGROUP_FIXED $f($v->0)"
      ;;
  esac
done

AFTER_MIN=$(cat /proc/sys/kernel/sched_util_clamp_min 2>/dev/null)
AFTER_RT=$(cat /proc/sys/kernel/sched_util_clamp_min_rt_default 2>/dev/null)
AFTER_MAX=$(cat /proc/sys/kernel/sched_util_clamp_max 2>/dev/null)

{
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] apply uclamp_min: ${BEFORE_MIN}->${AFTER_MIN}, rt: ${BEFORE_RT}->${AFTER_RT}, max: ${AFTER_MAX}"
  if [ -n "$CGROUP_FIXED" ]; then
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] cgroup fixed:$CGROUP_FIXED"
  fi
} >> "$LOG"
exit 0
