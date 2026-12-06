# m2461 device tree (Meizu 21; fw ro.product.device=meizu21) (reverse-generated from Flyme 21 OTA)
Source: update.zip, post-build meizu/meizu_21_CN/meizu21:16/BQ2A.251016.001, SPL 2026-10-01, vendor SPL 2023-10-05.
SoC pineapple (SM8650), GKI 6.1.25-android14-11, boot hdr v4, init_boot, vendor_boot (lz4 ramdisk), Virtual A/B + compression,
all dynamic partitions erofs, userdata f2fs FBE, vendor FCM target-level 8, vendor/first API 34, density 480.
Unverified: BOARD_SUPER_PARTITION_SIZE (set 0), kernel modules list, sepolicy, camera/audio blobs list.

## 构建完整刷机包（fastboot 线刷）

产物是一组 fastboot 镜像：PixelOS 自己编译出 `boot init_boot dtbo system system_ext product`，其余分区沿用魅族 21 官方 Flyme 21 的原厂镜像。不产出 OTA zip，因为 vendor_boot 用的是原厂镜像，`m pixelos` 会失败。

### 1. 环境
- Linux x86_64（Ubuntu 22.04+ 或 WSL2），磁盘 ≥ 400 GB；内存最好 ≥ 32 GB，不够就加 swap，否则 soong 分析阶段会被 OOM 杀掉。
- 已安装 AOSP 构建依赖、`repo`、`git-lfs`、`ccache`，以及 [payload-dumper-go](https://github.com/ssut/payload-dumper-go)（用来解原厂 OTA）。
- 手机需已解锁 bootloader。

### 2. 同步源码并放入本仓库
```bash
mkdir pixelos && cd pixelos
repo init -u https://github.com/PixelOS-AOSP/android_manifest.git -b seventeen --git-lfs --depth=1
repo sync -c -j8 --no-clone-bundle --no-tags --optimized-fetch
git clone https://github.com/16Back233/device_meizu_m2461 device/meizu/m2461
git clone https://github.com/16Back233/vendor_meizu_m2461 vendor/meizu/m2461
git clone https://github.com/16Back233/patches_m2461 ../patches_m2461
bash ../patches_m2461/apply.sh     # 给 13 个 AOSP 项目打补丁（基准提交见该仓库 README）
```
若某个补丁打不上，先把对应项目 `git checkout` 到补丁仓库 README 里列出的基准提交。

### 3. 准备原厂镜像
从官方 Flyme 21 完整包（`update.zip`，build `BQ2A.251016.001`）中取出 `payload.bin` 并解包：
```bash
mkdir stock && cd stock
unzip -o /path/to/update.zip payload.bin
payload-dumper-go -o . payload.bin
cd ..
```
构建时需要 4 个，放进 vendor 仓库：
```bash
for p in vendor odm vendor_dlkm system_dlkm; do cp stock/$p.img vendor/meizu/m2461/images/; done
```
刷机时另外还需要原厂的 `vendor_boot.img vbmeta.img vbmeta_system.img`（第 5 步会用到）。

### 4. 编译
```bash
source build/envsetup.sh
export USE_CCACHE=1 SOONG_INCREMENTAL_ANALYSIS=false   # 关掉增量分析，降低内存占用
lunch custom_m2461-cp2a-user        # 调试版用 custom_m2461-cp2a-userdebug
m -j8                               # 只出镜像，不要用 m pixelos
```
产物在 `out/target/product/m2461/`。注意：其中的 `vendor_boot.img` 是空文件，不要使用。

### 5. 组装刷机包
```bash
OUT=out/target/product/m2461
PKG=m2461-pixelos-$(date +%Y%m%d); mkdir -p $PKG
cp $OUT/{boot,init_boot,dtbo,system,system_ext,product}.img $PKG/
cp vendor/meizu/m2461/images/{vendor,odm,vendor_dlkm,system_dlkm}.img $PKG/
cp stock/{vendor_boot,vbmeta,vbmeta_system}.img $PKG/
cat > $PKG/flash-all.sh <<'SH'
#!/bin/bash
# 在 bootloader（fastboot）模式下运行。会清空全部用户数据！
set -e; cd "$(dirname "$0")"
sha256sum -c --quiet SHA256SUMS
S=$(fastboot getvar current-slot 2>&1 | sed -n 's/^current-slot: *//p')
fastboot --disable-verity --disable-verification flash vbmeta_$S vbmeta.img
fastboot --disable-verity --disable-verification flash vbmeta_system_$S vbmeta_system.img
fastboot reboot fastboot                     # 进入 fastbootd 才能刷逻辑分区
for p in system system_ext product; do fastboot resize-logical-partition ${p}_$S 0; done
for p in system system_ext product vendor odm vendor_dlkm system_dlkm; do fastboot flash ${p}_$S $p.img; done
for p in boot init_boot dtbo vendor_boot; do fastboot flash ${p}_$S $p.img; done
fastboot -w
fastboot reboot
SH
chmod +x $PKG/flash-all.sh
(cd $PKG && sha256sum *.img > SHA256SUMS)
zip -r $PKG.zip $PKG
```
刷机：手机进入 bootloader（关机后按住 电源 + 音量下），连上电脑，运行 `bash flash-all.sh`。脚本会关闭 AVB 校验（镜像未签名），并**清空数据**。首次开机可能需要几分钟。Windows 上可以照脚本里的命令逐条用 `fastboot.exe` 执行。

### 注意
- `TARGET_ARCH_VARIANT` 必须保持 `armv8-2a-dotprod`：骁龙 8 Gen 3 关闭了 SVE，用 armv9-a 编译出来的 init 会 SIGILL，开机卡在第一屏。
- 刷之前先确认没有未完成的 OTA 快照（`fastboot getvar snapshot-update-status` 应为 `none`）。
- 想回原厂，就用同一份 payload 解出的全部镜像按相同方式刷回。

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
