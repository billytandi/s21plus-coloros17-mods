#!/system/bin/sh
# ColorOS 17 Volume Curve + CS35L41 Speaker Gain Fix (Bug 3) - post-fs-data stage
MODDIR=${0%/*}
F="$MODDIR/files"
LOG=/data/local/tmp/coloros_volume_curve_fix.log
exec >> "$LOG" 2>&1
BOOT=$(getprop sys.boot_completed)
echo "[$(date)] post-fs-data start boot=$BOOT pid=$$ moddir=$MODDIR"

bind_one() {
    src="$1"
    dst="$2"
    if [ ! -f "$src" ]; then
        echo "[$(date)] ERROR: missing $src"
        return 1
    fi
    chmod 644 "$src" 2>/dev/null
    chown 0:0 "$src" 2>/dev/null
    chcon u:object_r:vendor_configs_file:s0 "$src" 2>/dev/null
    while grep -q " $dst " /proc/self/mountinfo 2>/dev/null; do
        umount "$dst" 2>/dev/null || umount -l "$dst" 2>/dev/null || break
    done
    mount -o bind "$src" "$dst"
    rc=$?
    echo "[$(date)] bind $dst rc=$rc"
    return $rc
}

rc=0
bind_one "$F/default_volume_tables.xml" /vendor/etc/default_volume_tables.xml || rc=1
bind_one "$F/mixer_gains.xml" /vendor/etc/mixer_gains.xml || rc=1

if [ "$BOOT" = "1" ]; then
    killall audioserver 2>/dev/null
    # Audio HAL reads mixer_gains.xml on init; restart it once so +3dB takes effect immediately
    HAL_PID=$(pidof android.hardware.audio.service 2>/dev/null)
    if [ -n "$HAL_PID" ]; then
        kill "$HAL_PID" 2>/dev/null
    fi
    sleep 3
    echo "[$(date)] audioserver pid=$(pidof audioserver) hal pid=$(pidof android.hardware.audio.service)"
fi
echo "[$(date)] post-fs-data done rc=$rc"
exit $rc
