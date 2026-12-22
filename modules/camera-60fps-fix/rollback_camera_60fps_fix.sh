#!/system/bin/sh
# Rollback ColorOS 17 Camera 60fps Unlock (4K60 + 1080p60)
# Usage: su -mm -c "sh /data/adb/modules/coloros_camera_60fps_fix/rollback_camera_60fps_fix.sh [--remove]"
MODDIR=/data/adb/modules/coloros_camera_60fps_fix

for DST in \
  /vendor/lib64/libexynoscamera3.so \
  /odm/etc/camera/config/camera_unit_config \
  /odm/etc/camera/config/camera_unit_feature_config.protobuf \
  /product/framework/coloros-camera-donor/etc/camera/config/camera_unit_config \
  /product/framework/coloros-camera-donor/etc/camera/config/camera_unit_feature_config.protobuf; do
    while grep -q " $DST " /proc/self/mountinfo 2>/dev/null; do
        umount "$DST" 2>/dev/null || umount -l "$DST" 2>/dev/null || break
    done
done

if [ "$1" = "--remove" ]; then
    rm -rf "$MODDIR"
    echo "Module removed: $MODDIR"
elif [ -d "$MODDIR" ]; then
    touch "$MODDIR/disable"
    echo "Module disabled: $MODDIR/disable"
fi

killall vendor.samsung.hardware.camera.provider@4.0-service_64 cameraserver 2>/dev/null
am force-stop com.oplus.camera 2>/dev/null
sleep 2
echo "ROLLBACK_OK MOD60=$(grep -c coloros_camera_60fps_fix /proc/self/mountinfo 2>/dev/null) camera_provider=$(pidof vendor.samsung.hardware.camera.provider@4.0-service_64)"
exit 0
