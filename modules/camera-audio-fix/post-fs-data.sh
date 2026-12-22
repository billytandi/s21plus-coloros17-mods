#!/system/bin/sh
# ColorOS 17 Camera Audio Fix - post-fs-data stage (KernelSU Next built-in)
# Dipicu lewat /odm/etc/init/zz_camera_audio_fix.rc -> /data/adb/coloros_camera_audio_fix/boot_apply.sh -> ksud post-fs-data
MODDIR=${0%/*}
LOG=/data/local/tmp/coloros_camera_audio_fix.log
exec >> "$LOG" 2>&1
echo "[$(date)] post-fs-data start boot=$(getprop sys.boot_completed) pid=$$ moddir=$MODDIR"

chmod 644 "$MODDIR/liboplusmediaplayerservice.so" "$MODDIR/OplusCamera_patched.apk" "$MODDIR/audio.primary.exynos2100.so" 2>/dev/null

# 1) Patch OZO setParameters di liboplusmediaplayerservice.so (32-bit mediaserver)
if [ -f "$MODDIR/liboplusmediaplayerservice.so" ]; then
    mount --bind "$MODDIR/liboplusmediaplayerservice.so" /system_ext/lib/liboplusmediaplayerservice.so
    echo "[$(date)] mount lib rc=$?"
    killall mediaserver 2>/dev/null
fi

# 2) Patch Audio HAL Exynos (t2s): matikan paksa mode camcoder 24-bit 4-ch.
#    get_rec_format (0x27998) & get_rec_multi_mic (0x279ec) dipatch jadi "movs r0,#0; bx lr"
#    sehingga HAL merekam via jalur normal PCM 16-bit 2-ch (sama seperti Voice Recorder).
if [ -f "$MODDIR/audio.primary.exynos2100.so" ]; then
    mount --bind "$MODDIR/audio.primary.exynos2100.so" /vendor/lib/hw/audio.primary.exynos2100.so
    echo "[$(date)] mount audio hal rc=$?"
fi

# 3) Restart audio stack agar binary HAL ter-patch benar-benar termuat
#    (boot_apply baru jalan setelah boot_completed=1, services sudah hidup lebih dulu)
setprop ctl.restart vendor.audio-hal 2>/dev/null
sleep 1
setprop ctl.restart audioserver 2>/dev/null
sleep 1
am force-stop com.oplus.camera 2>/dev/null

# 4) Spawn detached late applier untuk APK (harus setelah PackageManager scan)
if [ -x /data/adb/ksu/bin/busybox ]; then
    /data/adb/ksu/bin/busybox setsid sh "$MODDIR/apply_late.sh" </dev/null >/dev/null 2>&1 &
else
    sh "$MODDIR/apply_late.sh" </dev/null >/dev/null 2>&1 &
fi
echo "[$(date)] spawned late applier"
exit 0
