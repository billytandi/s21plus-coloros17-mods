#!/system/bin/sh
# Rollback ColorOS 17 Volume Curve + Speaker Gain Fix (Bug 3)
# Usage: su -mm -c "sh /data/adb/modules/coloros_volume_curve_fix/rollback_volume_curve_fix.sh [--remove]"
MODDIR=/data/adb/modules/coloros_volume_curve_fix
REMOVE=0
if [ "$1" = "--remove" ]; then
    REMOVE=1
fi

echo "[$(date)] rollback start remove=$REMOVE"

for DST in /vendor/etc/default_volume_tables.xml /vendor/etc/mixer_gains.xml; do
    while grep -q " $DST " /proc/self/mountinfo 2>/dev/null; do
        umount "$DST" 2>/dev/null || umount -l "$DST" 2>/dev/null || break
    done
done

if [ "$REMOVE" = "1" ]; then
    rm -rf "$MODDIR"
    echo "Module removed: $MODDIR"
elif [ -d "$MODDIR" ]; then
    touch "$MODDIR/disable"
    echo "Module disabled: $MODDIR/disable"
fi

if [ "$(getprop sys.boot_completed)" = "1" ]; then
    killall audioserver 2>/dev/null
    HAL_PID=$(pidof android.hardware.audio.service 2>/dev/null)
    if [ -n "$HAL_PID" ]; then
        kill "$HAL_PID" 2>/dev/null
    fi
    sleep 3
    echo "audioserver pid=$(pidof audioserver) hal pid=$(pidof android.hardware.audio.service)"
fi

echo "--- mountinfo baseline ---"
echo "MOD60=$(grep -c coloros_camera_60fps_fix /proc/self/mountinfo)"
echo "AUDIO=$(grep -c coloros_camera_audio_fix /proc/self/mountinfo)"
echo "USB_M=$(grep -c coloros_usb_audio_fix /proc/self/mountinfo)"
echo "VOL_M=$(grep -c coloros_volume_curve_fix /proc/self/mountinfo)"
echo "DVT_M=$(grep -c default_volume_tables.xml /proc/self/mountinfo)"
echo "MIX_M=$(grep -c mixer_gains.xml /proc/self/mountinfo)"
echo "[$(date)] rollback done"
exit 0
