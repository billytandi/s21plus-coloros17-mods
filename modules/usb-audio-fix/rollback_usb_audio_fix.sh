#!/system/bin/sh
# Rollback Bug 1 (coloros_usb_audio_fix) — lepas bind-mount, disable modul, restart audioserver
MODDIR=/data/adb/modules/coloros_usb_audio_fix
DST_MAIN=/vendor/etc/audio_policy_configuration.xml
DST_USB=/vendor/etc/usb_audio_policy_configuration.xml

while grep -q " $DST_MAIN " /proc/self/mountinfo 2>/dev/null; do
    umount "$DST_MAIN" 2>/dev/null || umount -l "$DST_MAIN" 2>/dev/null || break
done
while grep -q " $DST_USB " /proc/self/mountinfo 2>/dev/null; do
    umount "$DST_USB" 2>/dev/null || umount -l "$DST_USB" 2>/dev/null || break
done

if [ -d "$MODDIR" ]; then
    touch "$MODDIR/disable"
fi

if [ "$1" = "--remove" ] && [ -d "$MODDIR" ]; then
    rm -rf "$MODDIR"
    echo "MODULE_REMOVED=$MODDIR"
fi

killall audioserver 2>/dev/null
sleep 3

MOD60=$(grep -c coloros_camera_60fps_fix /proc/self/mountinfo 2>/dev/null)
AUDIO=$(grep -c coloros_camera_audio_fix /proc/self/mountinfo 2>/dev/null)
USB_M=$(grep -c coloros_usb_audio_fix /proc/self/mountinfo 2>/dev/null)
echo "ROLLBACK_OK MOD60=$MOD60 AUDIO=$AUDIO USB_M=$USB_M audioserver=$(pidof audioserver)"
