for p in \
  /odm/etc/camera/config/camera_unit_config \
  /odm/etc/camera/config/camera_unit_feature_config.protobuf \
  /product/framework/coloros-camera-donor/etc/camera/config/camera_unit_config \
  /product/framework/coloros-camera-donor/etc/camera/config/camera_unit_feature_config.protobuf; do
  umount "$p" 2>/dev/null
done
echo "=== ORIG SELINUX ==="
ls -Z /odm/etc/camera/config/camera_unit_config /product/framework/coloros-camera-donor/etc/camera/config/camera_unit_config
mkdir -p /data/local/tmp/cfgpatch
mv -f /data/local/tmp/new_camera_unit_config /data/local/tmp/cfgpatch/patch_camera_unit_config
mv -f /data/local/tmp/new_camera_unit_feature_config.protobuf /data/local/tmp/cfgpatch/patch_camera_unit_feature_config.protobuf
chmod 644 /data/local/tmp/cfgpatch/patch_camera_unit_config /data/local/tmp/cfgpatch/patch_camera_unit_feature_config.protobuf
chown 0:0 /data/local/tmp/cfgpatch/patch_camera_unit_config /data/local/tmp/cfgpatch/patch_camera_unit_feature_config.protobuf
mount -o bind /data/local/tmp/cfgpatch/patch_camera_unit_config /odm/etc/camera/config/camera_unit_config
mount -o bind /data/local/tmp/cfgpatch/patch_camera_unit_feature_config.protobuf /odm/etc/camera/config/camera_unit_feature_config.protobuf
mount -o bind /data/local/tmp/cfgpatch/patch_camera_unit_config /product/framework/coloros-camera-donor/etc/camera/config/camera_unit_config
mount -o bind /data/local/tmp/cfgpatch/patch_camera_unit_feature_config.protobuf /product/framework/coloros-camera-donor/etc/camera/config/camera_unit_feature_config.protobuf
am force-stop com.oplus.camera
echo "cfgpatch=$(grep -c cfgpatch /proc/self/mountinfo) hal60=$(grep -c libexynoscamera3 /proc/self/mountinfo) audiofix=$(grep -c coloros_camera_audio_fix /proc/self/mountinfo)"
echo "=== BOOT_APPLY ==="
cat /data/adb/coloros_camera_audio_fix/boot_apply.sh 2>/dev/null