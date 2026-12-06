# Generated from Flyme 21 OTA (meizu/meizu_21_CN/meizu21:16, BQ2A.251016.001), vendor level 34
DEVICE_PATH := device/meizu/m2461

TARGET_ARCH := arm64
# SM8650 cores are ARMv9 but Qualcomm disables SVE/SVE2 (no "sve" in /proc/cpuinfo);
# -march=armv9-a emits SVE and init dies with SIGILL -> kernel panic (reboot reason 0x1B).
TARGET_ARCH_VARIANT := armv8-2a-dotprod
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_VARIANT := generic
TARGET_BOARD_PLATFORM := pineapple
TARGET_BOOTLOADER_BOARD_NAME := pineapple
TARGET_NO_BOOTLOADER := true

# Kernel: GKI 6.1.25-android14-11, prebuilt
BOARD_BOOT_HEADER_VERSION := 4
BOARD_KERNEL_PAGESIZE := 4096
TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/prebuilts/kernel
TARGET_PREBUILT_DTB := $(DEVICE_PATH)/prebuilts/dtb
BOARD_PREBUILT_DTBOIMAGE := $(DEVICE_PATH)/prebuilts/dtbo.img
BOARD_BOOTCONFIG := androidboot.hardware=qcom androidboot.memcg=1 androidboot.usbcontroller=a600000.dwc3 androidboot.load_modules_parallel=true androidboot.console=ttyMSM0
BOARD_VENDOR_KERNEL_CMDLINE := video=vfb:640x400,bpp=32,memsize=3072000 console=ttyMSM0,115200n8 earlycon qcom_geni_serial.con_enabled=1 nosoftlockup sysrq_always_enabled
BOARD_INIT_BOOT_IMAGE_PARTITION_SIZE := 8388608
BOARD_BOOTIMAGE_PARTITION_SIZE := 100663296
BOARD_USES_RECOVERY_AS_BOOT :=

# Partitions
AB_OTA_UPDATER := true
AB_OTA_PARTITIONS := boot init_boot dtbo system system_ext product vendor odm vendor_dlkm system_dlkm
BOARD_SUPER_PARTITION_GROUPS := qti_dynamic_partitions
BOARD_QTI_DYNAMIC_PARTITIONS_PARTITION_LIST := system system_ext product vendor odm vendor_dlkm system_dlkm
# group size is from the OTA manifest; super size 9663676416 (9 GiB = group + 4 MiB) is INFERRED, verify with `fastboot getvar super-partition-size`
BOARD_SUPER_PARTITION_SIZE := 9663676416
BOARD_QTI_DYNAMIC_PARTITIONS_SIZE := 9659482112
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_SYSTEM_EXTIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_PRODUCTIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_USERDATAIMAGE_FILE_SYSTEM_TYPE := f2fs
TARGET_COPY_OUT_VENDOR := vendor
TARGET_COPY_OUT_ODM := odm

# AVB off for bring-up: flash vbmeta with --disable-verity --disable-verification
BOARD_AVB_ENABLE := false

# VINTF: vendor FCM target-level 8 (Android 14)
DEVICE_MANIFEST_FILE := $(DEVICE_PATH)/vintf/manifest_pineapple.xml

# Kernel modules (vendor ramdisk loads these first; vendor_dlkm has 310 more)
BOARD_RECOVERY_KERNEL_MODULES_LOAD := $(shell cat $(DEVICE_PATH)/modules/modules.load.recovery)


# Stock vendor-side images used verbatim (labels/xattrs/hashtree already correct)
BOARD_PREBUILT_VENDORIMAGE := vendor/meizu/m2461/images/vendor.img
BOARD_PREBUILT_ODMIMAGE := vendor/meizu/m2461/images/odm.img
BOARD_PREBUILT_VENDOR_DLKMIMAGE := vendor/meizu/m2461/images/vendor_dlkm.img
BOARD_PREBUILT_SYSTEM_DLKMIMAGE := vendor/meizu/m2461/images/system_dlkm.img
# vendor_boot, dtbo are flashed from stock (img/vendor_boot.img); not built here

# Partition layout: everything on its own dynamic partition
TARGET_COPY_OUT_PRODUCT := product
TARGET_COPY_OUT_SYSTEM_EXT := system_ext
TARGET_COPY_OUT_VENDOR_DLKM := vendor_dlkm
TARGET_COPY_OUT_SYSTEM_DLKM := system_dlkm

# Display (1260x2800, 480 dpi)
TARGET_SCREEN_WIDTH := 1260
TARGET_SCREEN_HEIGHT := 2800
BOARD_INIT_BOOT_HEADER_VERSION := 4

# mkbootimg needs explicit header versions
BOARD_MKBOOTIMG_ARGS += --header_version $(BOARD_BOOT_HEADER_VERSION)
BOARD_MKBOOTIMG_INIT_ARGS += --header_version $(BOARD_INIT_BOOT_HEADER_VERSION)

# SELinux: vendor policy is prebuilt (34.0); only system_ext additions here
SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy_system_ext

# VINTF: declare QTI vendor HALs shipped by the stock vendor image
DEVICE_FRAMEWORK_COMPATIBILITY_MATRIX_FILE += hardware/qcom-caf/common/vendor_framework_compatibility_matrix.xml
DEVICE_FRAMEWORK_COMPATIBILITY_MATRIX_FILE += $(DEVICE_PATH)/vintf/framework_compatibility_matrix_meizu.xml

# SELinux enforcing (system_ext rules in sepolicy_system_ext). For bring-up debugging on
# userdebug only, add: BOARD_KERNEL_CMDLINE += androidboot.selinux=permissive

# /metadata mount point in the system root (first-stage mounts metadata; without it
# vold can't read the FBE metadata key, /data never mounts and keystore2 aborts).
BOARD_USES_METADATA_PARTITION := true

# Stock init_boot ramdisk is LZ4 (kernel supports gzip/lz4/zstd; match stock)
BOARD_RAMDISK_USE_LZ4 := true

# Camera: cameraserver writes the client package into this vendor tag on configureStreams.
# Stock camx only allows Meizu-only sizes (200MP high-pixel, 4080x3060 superres) when the
# package is com.meizu.media.camera (CheckValidStreamConfig).
$(call soong_config_set,camera,package_name,com.meizu.device.package_name)
