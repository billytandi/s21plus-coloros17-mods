#!/system/bin/sh
# ColorOS 17 USB Audio Policy Fix (Bug 1) - post-fs-data stage
MODDIR=${0%/*}
F="$MODDIR/files"
LOG=/data/local/tmp/coloros_usb_audio_fix.log
exec >> "$LOG" 2>&1
BOOT=$(getprop sys.boot_completed)
echo "[$(date)] post-fs-data start boot=$BOOT pid=$$ moddir=$MODDIR"

chmod 644 "$F/audio_policy_configuration.xml" "$F/usb_audio_policy_configuration.xml" 2>/dev/null
chown 0:0 "$F/audio_policy_configuration.xml" "$F/usb_audio_policy_configuration.xml" 2>/dev/null
chcon u:object_r:vendor_configs_file:s0 "$F/audio_policy_configuration.xml" "$F/usb_audio_policy_configuration.xml" 2>/dev/null

bind_one() {
    src="$1"
    dst="$2"
    [ -f "$src" ] || return 1
    while grep -q " $dst " /proc/self/mountinfo 2>/dev/null; do
        umount "$dst" 2>/dev/null || umount -l "$dst" 2>/dev/null || break
    done
    mount -o bind "$src" "$dst"
    rc=$?
    echo "[$(date)] bind $dst rc=$rc"
    return $rc
}

bind_one "$F/audio_policy_configuration.xml" /vendor/etc/audio_policy_configuration.xml
bind_one "$F/usb_audio_policy_configuration.xml" /vendor/etc/usb_audio_policy_configuration.xml

if [ "$BOOT" = "1" ]; then
    killall audioserver 2>/dev/null
    sleep 3
    echo "[$(date)] audioserver restarted pid=$(pidof audioserver)"
fi
echo "[$(date)] post-fs-data done"
exit 0
