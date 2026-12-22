#!/system/bin/sh
# Detached late applier: wait until boot completed (PackageManager scan done), mount patched APK
MODDIR=${0%/*}
LOG=/data/local/tmp/coloros_camera_audio_fix.log
exec >> "$LOG" 2>&1
echo "[$(date)] apply_late start pid=$$ boot=$(getprop sys.boot_completed)"
i=0
while [ "$(getprop sys.boot_completed)" != "1" ]; do
    sleep 1
    i=$((i + 1))
    if [ "$i" -ge 180 ]; then
        echo "[$(date)] timeout waiting sys.boot_completed, skip apk mount"
        exit 0
    fi
done
sleep 3
if [ -f "$MODDIR/OplusCamera_patched.apk" ]; then
    mount --bind "$MODDIR/OplusCamera_patched.apk" /my_product/app/OplusCamera/OplusCamera.apk
    echo "[$(date)] mount apk rc=$?"
fi
# Safety net: pastikan mount Audio HAL masih ada; kalau tidak, mount + restart audio stack
if [ -f "$MODDIR/audio.primary.exynos2100.so" ]; then
    if ! grep -q "/vendor/lib/hw/audio.primary.exynos2100.so" /proc/mounts; then
        mount --bind "$MODDIR/audio.primary.exynos2100.so" /vendor/lib/hw/audio.primary.exynos2100.so
        echo "[$(date)] late remount audio hal rc=$?"
        setprop ctl.restart vendor.audio-hal 2>/dev/null
        sleep 1
        setprop ctl.restart audioserver 2>/dev/null
    fi
fi
am force-stop com.oplus.camera 2>/dev/null
echo "[$(date)] apply_late done"
grep -E "OplusCamera.apk|liboplusmediaplayerservice.so|audio.primary.exynos2100.so" /proc/mounts
exit 0
