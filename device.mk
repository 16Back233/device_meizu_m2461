LOCAL_PATH := $(call my-dir)

# Virtual A/B + dynamic partitions (from stock OTA / vendor build.prop)
$(call inherit-product, $(SRC_TARGET_DIR)/product/virtual_ab_ota/launch_with_vendor_ramdisk.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/virtual_ab_ota/compression.mk)
PRODUCT_USE_DYNAMIC_PARTITIONS := true

# Generic (GKI) ramdisk in init_boot, like stock: first-stage init + snapuserd_ramdisk
# (needed for Virtual A/B compressed snapshots) + toolbox + ramdisk build.prop
$(call inherit-product, $(SRC_TARGET_DIR)/product/generic_ramdisk.mk)
PRODUCT_SHIPPING_API_LEVEL := 34

# fstab.qcom lives in stock vendor_boot (flashed from stock), not copied here

# Vendor-side images are prebuilt; this tree only needs the vendor makefile hook
$(call inherit-product, vendor/meizu/m2461/m2461-vendor.mk)
$(call inherit-product, vendor/meizu/m2461/telephony/telephony.mk)
$(call inherit-product, vendor/meizu/m2461/wfd/wfd.mk)

PRODUCT_PACKAGES += TeleServiceResM2461
PRODUCT_COPY_FILES += \
    device/meizu/m2461/configs/telephony/permissions.xml:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/permissions/meizu-m2461-telephony.xml \
    device/meizu/m2461/configs/telephony/init.m2461.qspa.rc:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/init/init.m2461.qspa.rc \
    device/meizu/m2461/configs/telephony/qti-audio-system-packages.xml:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/sysconfig/m2461-qti-audio-system-packages.xml

# Stock vendor is VNDK 34: ship com.android.vndk.v34 in system_ext
PRODUCT_EXTRA_VNDK_VERSIONS := 34

# Only the Flyme camera: no Aperture (and its Lens launcher / overlay) from vendor/lineage.
PRODUCT_NO_CAMERA := true

# Flyme DeviceHelper uses the original model code to select the main camera configuration.
PRODUCT_PRODUCT_PROPERTIES += ro.product.flyme.model=M2461

# Stock Flyme camera (system app) + algorithm libs; let it see aux (all) cameras
PRODUCT_PACKAGES += FlymeCamera FrameworksResM2461 SystemUIResM2461 SettingsResM2461 LauncherResM2461 SettingsProviderResM2461 WifiResM2461
PRODUCT_SYSTEM_PROPERTIES += \
    vendor.camera.aux.packagelist=com.meizu.media.camera,org.codeaurora.snapcam \
    persist.vendor.camera.privapp.list=com.meizu.media.camera,org.codeaurora.snapcam \
    ro.vendor.camera.no_vts=1

# Vibrator HAL lists prebaked effects but plays nothing for them (stock uses RichTap):
# play predefined effects as composition primitives (frameworks/base DeviceAdapter).
PRODUCT_SYSTEM_PROPERTIES += ro.vibrator.prebaked_as_primitives=true
# Flyme-style: render prebaked effects and primitives with RichTap HE patterns (VibratorController)
PRODUCT_SYSTEM_PROPERTIES += ro.vibrator.richtap_haptics=true
# Drop Pixel Launcher swipe-threshold haptic (all-apps open / recents pause), Flyme-like
PRODUCT_SYSTEM_PROPERTIES += ro.vibrator.drop_launcher_swipe_threshold=true
# Apple-style system haptics (android.os.AppleHaptics) over RichTap
PRODUCT_SYSTEM_PROPERTIES += ro.vibrator.apple_haptics=true
# Stock Flyme auto-brightness hysteresis / fast adaptation / 1.5 s up 11 s down ramps
PRODUCT_SYSTEM_PROPERTIES += ro.display.flyme_auto_brightness=true

# Flyme-style mBack on the gesture handle (SystemUI MBackController): tap = back, long touch = home
PRODUCT_SYSTEM_PROPERTIES += ro.systemui.mback_default=true
PRODUCT_COPY_FILES += \
    device/meizu/m2461/ndt.kl:$(TARGET_COPY_OUT_SYSTEM)/usr/keylayout/ndt.kl \
    device/meizu/m2461/main_touch.kl:$(TARGET_COPY_OUT_SYSTEM)/usr/keylayout/main_touch.kl

# Gesture navigation (mBack) out of the box is set by SystemUI's MBackController on first boot.
# Not via /product/overlay/config/config.xml: a partition config leaves every unlisted product
# overlay disabled (Google config overlays -> android.ext.services missing -> system_server loop).

# Panel brightness map + auto-brightness tuning (stock Flyme values), picked by SDM port 131
PRODUCT_COPY_FILES += \
    device/meizu/m2461/configs/displayconfig/display_port_131.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/displayconfig/display_port_131.xml

# Screen-off fingerprint: touch panel FOD gesture (PhoneWindowManager) -> SystemUI AOD interrupt
PRODUCT_SYSTEM_PROPERTIES += ro.m2461.screen_off_fod=true
PRODUCT_SYSTEM_PROPERTIES += ro.m2461.aod=true

# Ring light (灵动环) rule engine in system_server, stock aw_light HAL:
# frameworks/base/services/core/java/com/android/server/lights/ring/.
PRODUCT_SYSTEM_PROPERTIES += ro.m2461.ring_light=true
PRODUCT_SYSTEM_PROPERTIES += ro.m2461.touch_high_rate=true
PRODUCT_SYSTEM_PROPERTIES += ro.m2461.battery_soh_path=/sys/class/meizu/charger/wired/soh
PRODUCT_SYSTEM_PROPERTIES += ro.m2461.battery_date_from_model=true
# Stock Flyme default colour mode is 264 (Natural); default here to 266 (Professional, D65).
PRODUCT_SYSTEM_PROPERTIES += persist.sys.sf.native_mode=266

# Ultrasonic fingerprint: framework finger-down events for qfp-daemon
PRODUCT_COPY_FILES += \
    device/meizu/m2461/configs/init/init.m2461.fingerprint.rc:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/init/init.m2461.fingerprint.rc

# Flyme camera AI scene model + scene packs it reads from /system/media (missing -> AsdDetectAlgo crash)
PRODUCT_COPY_FILES += \
    vendor/meizu/m2461/camera/media/aiscene_model.tflite:$(TARGET_COPY_OUT_SYSTEM)/media/aiscene_model.tflite \
    vendor/meizu/m2461/camera/media/foodscene.zip:$(TARGET_COPY_OUT_SYSTEM)/media/foodscene.zip \
    vendor/meizu/m2461/camera/media/landscapescene.zip:$(TARGET_COPY_OUT_SYSTEM)/media/landscapescene.zip \
    vendor/meizu/m2461/camera/media/textscene.zip:$(TARGET_COPY_OUT_SYSTEM)/media/textscene.zip

# Use the stock Meizu HAL speaker surround preset. The product property overrides
# the stock vendor image, which advertises the Android Spatializer.
PRODUCT_SYSTEM_PROPERTIES += ro.m2461.speaker_stereo=true
PRODUCT_PRODUCT_PROPERTIES += ro.audio.monitorRotation=true
PRODUCT_PRODUCT_PROPERTIES += ro.audio.spatializer_enabled=false

# Classic Bluetooth headset profiles from stock Flyme's product build.prop.
PRODUCT_PRODUCT_PROPERTIES += \
    bluetooth.profile.a2dp.source.enabled=true \
    bluetooth.profile.avrcp.target.enabled=true \
    bluetooth.profile.hfp.ag.enabled=true

# Use the QTI EN-DC policy for Flyme Smart 5G on this device.
PRODUCT_SYSTEM_PROPERTIES += ro.m2461.flyme_smart_5g=true

# Stock Flyme defaults to NR/LTE/GSM/WCDMA on both SIM slots.
PRODUCT_SYSTEM_PROPERTIES += ro.telephony.default_network=26,26

# 20 media volume steps: one press = one step of the ring light's volume effect (49), which
# fills at 20 (15 steps moved it 1 or 2 units per press).
PRODUCT_SYSTEM_PROPERTIES += ro.config.media_vol_steps=20

# System_ext init additions (stops the crash-looping vendor.atfwd).
PRODUCT_COPY_FILES += \
    device/meizu/m2461/init/init.m2461.rc:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/init/init.m2461.rc

# Miracast: stock Flyme system build.prop values (Qualcomm WFD stack in vendor/meizu/m2461/wfd).
PRODUCT_SYSTEM_EXT_PROPERTIES += \
    persist.debug.wfd.enable=1 \
    persist.sys.wfd.virtual=0

# One Mind PerfCore re-implementation (frameworks/base/services/.../m2461perf): stock Flyme
# per-app / per-scene policy, user overrides in Settings > Battery > One Mind.
PRODUCT_COPY_FILES += \
    device/meizu/m2461/configs/perfcore/perf_config.xml:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/perfcore/perf_config.xml \
    device/meizu/m2461/configs/perfcore/thermal_config.xml:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/perfcore/thermal_config.xml \
    device/meizu/m2461/configs/zram/m2461_zram.sh:$(TARGET_COPY_OUT_SYSTEM_EXT)/bin/m2461_zram.sh \
    device/meizu/m2461/configs/zram/m2461_zram.rc:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/init/m2461_zram.rc
