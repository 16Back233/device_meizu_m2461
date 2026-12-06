# PixelOS 17 product for MEIZU 21 (m2461, SM8650 pineapple)
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base_telephony.mk)
$(call inherit-product, $(LOCAL_PATH)/device.mk)
$(call inherit-product, vendor/custom/config/common_full_phone.mk)

CUSTOM_BUILD := m2461
PRODUCT_NAME := custom_m2461
PRODUCT_DEVICE := m2461
PRODUCT_BRAND := meizu
PRODUCT_MODEL := MEIZU 21
PRODUCT_MANUFACTURER := meizu

# Stock vendor_boot is kept (kernel modules, recovery, first-stage fstab)
PRODUCT_BUILD_VENDOR_BOOT_IMAGE := false

# Bring-up: pre-authorize this PC's adb key (userdebug only) and start adbd early.
# Remove both before sharing builds.
PRODUCT_ADB_KEYS := $(wildcard $(LOCAL_PATH)/adb_keys)
PRODUCT_PRODUCT_PROPERTIES += persist.sys.usb.config=adb
