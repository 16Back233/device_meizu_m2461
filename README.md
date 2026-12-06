# m2461 device tree (Meizu 21; fw ro.product.device=meizu21) (reverse-generated from Flyme 21 OTA)
Source: update.zip, post-build meizu/meizu_21_CN/meizu21:16/BQ2A.251016.001, SPL 2026-10-01, vendor SPL 2023-10-05.
SoC pineapple (SM8650), GKI 6.1.25-android14-11, boot hdr v4, init_boot, vendor_boot (lz4 ramdisk), Virtual A/B + compression,
all dynamic partitions erofs, userdata f2fs FBE, vendor FCM target-level 8, vendor/first API 34, density 480.
Unverified: BOARD_SUPER_PARTITION_SIZE (set 0), kernel modules list, sepolicy, camera/audio blobs list.

## Layout
- BoardConfig.mk / device.mk / meizu21.mk / AndroidProducts.mk: build config
- prebuilts/: GKI kernel (Image), dtb (from vendor_boot), dtbo.img, bootconfig
- rootdir/etc/: fstab.qcom, vendor init rc (142), odm ueventd
- modules/: ramdisk/recovery/vendor_dlkm load lists (310 vendor_dlkm .ko, Meizu mz_* modules among them)
- vintf/: manifest_pineapple.xml (FCM level 8), compatibility_matrix, manifest.d/ fragments
- sepolicy/: vendor contexts (sepolicy ver 34.0)
- props/: vendor and odm build.prop
- proprietary-files.txt (3262 vendor/odm files), hal-libs.txt (lib64/hw)

## Verified from the OTA
super group qti_dynamic_partitions = 9659482112 bytes (odm, product, system, system_dlkm, system_ext, vendor, vendor_dlkm), VAB compression lz4.
## Still inferred / missing
super partition size (9 GiB inferred), camera sensor config, audio policy tuning, display panel props, a real sepolicy source (only compiled cil).

## PixelOS 17 bring-up (2026-11-24)
- Product: `custom_m2461` (vendor/custom convention), tree symlinked into ~/pixelos/device/meizu/m2461 and vendor/meizu/m2461.
- vendor/odm/vendor_dlkm/system_dlkm: stock images used verbatim via BOARD_PREBUILT_*IMAGE (vendor/meizu/m2461/images -> ~/mz21-port/img).
- vendor_boot + dtbo: flash stock. AVB off: flash vbmeta with --disable-verity --disable-verification.
- NOT built/verified yet: breakfast, soong namespace, sepolicy neverallows vs vendor, A17 vs vendor level 34 compat matrix.
