# TWRP board configuration for the LG G Pad X 8.0 (T-Mobile), codename v521.
# Kernel and boot header values come from LG's stock V52120f recovery image (in the pinned
# KDZ); twrp/extract_kernel.py checks that header against them before every build.
# Tested on a V521 on 2026-12-19: boots, display, touch, adb, mounts, installs LineageOS 14.1.

DEVICE_PATH := device/lge/v521

# Architecture: 32-bit ARM. Every V521 kernel (stock and the official LineageOS 14.1 build) is a
# 32-bit zImage, so an arm64 TWRP panics at boot with "No init found". The LineageOS cm-14.1
# BoardConfig.mk also has a 64-bit block; its published builds use the 32-bit one.
TARGET_ARCH := arm
TARGET_ARCH_VARIANT := armv7-a-neon
TARGET_CPU_ABI := armeabi-v7a
TARGET_CPU_ABI2 := armeabi
TARGET_CPU_VARIANT := cortex-a53

TARGET_BOARD_PLATFORM := msm8952
TARGET_BOOTLOADER_BOARD_NAME := MSM8952
TARGET_NO_BOOTLOADER := true

# Kernel: LG's V52120f kernel (32-bit zImage with appended DTBs) from the stock recovery image.
# build-twrp.sh extracts it; it is never committed. Command line and ramdisk offset are LG's own:
# LG puts the ramdisk 32 MiB above the base (LineageOS uses 16 MiB), clear of the ~20 MB kernel.
TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/prebuilt/kernel
BOARD_KERNEL_BASE := 0x80000000
BOARD_KERNEL_PAGESIZE := 2048
BOARD_KERNEL_CMDLINE := console=ttyHSL0,115200,n8 androidboot.console=ttyHSL0 user_debug=30 msm_rtb.filter=0x237 ehci-hcd.park=3 androidboot.bootdevice=7824900.sdhci lpm_levels.sleep_disabled=1 earlyprintk androidboot.hardware=b3 vmalloc=300m androidboot.selinux=permissive
BOARD_MKBOOTIMG_ARGS := --ramdisk_offset 0x02000000 --tags_offset 0x00000100

# Partitions (bytes). Boot and recovery measured on a V521 on stock 7.0: 65,536 sectors
# of 512 bytes = 32 MiB each (the LineageOS cm-14.1 tree says 64 MiB, which is wrong here).
BOARD_FLASH_BLOCK_SIZE := 131072
BOARD_BOOTIMAGE_PARTITION_SIZE := 33554432
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 33554432
BOARD_SYSTEMIMAGE_PARTITION_SIZE := 3095707648
BOARD_USERDATAIMAGE_PARTITION_SIZE := 10711093248
BOARD_CACHEIMAGE_PARTITION_SIZE := 914120704
BOARD_CACHEIMAGE_FILE_SYSTEM_TYPE := ext4
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_USE_F2FS := true

# Recovery
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/recovery.fstab
TARGET_RECOVERY_PIXEL_FORMAT := "RGBX_8888"
TARGET_RECOVERY_QCOM_RTC_FIX := true
BOARD_HAS_NO_SELECT_BUTTON := true
BOARD_SUPPRESS_SECURE_ERASE := true
RECOVERY_SDCARD_ON_DATA := true

# TWRP
TW_THEME := portrait_hdpi
TW_BRIGHTNESS_PATH := "/sys/class/leds/lcd-backlight/brightness"
TW_MAX_BRIGHTNESS := 255
TW_DEFAULT_BRIGHTNESS := 160
TW_INPUT_BLACKLIST := "hbtp_vm"
TW_INCLUDE_NTFS_3G := true
TW_EXCLUDE_TWRPAPP := true
TW_EXCLUDE_SUPERSU := true
TW_USE_TOOLBOX := true

# Decrypting a stock-encrypted /data needs LG's keymaster blobs; not included yet.
# Without it, TWRP can still format /data (which removes the encryption) and install LineageOS.
TW_INCLUDE_CRYPTO := false

# Unblank the panel at start; common on Qualcomm devices of this era.
TW_SCREEN_BLANK_ON_BOOT := true

# LG's key combo (Volume Down + Power) reaches recovery only through the bootloader's
# "Factory data reset" screen. After two "Yes" answers, the V52120f aboot writes
# "recovery\n--wipe_data" to /misc before it starts recovery, and TWRP would act on it
# and wipe /data. With this flag TWRP ignores that request, so the combo just opens TWRP.
TW_IGNORE_MISC_WIPE_DATA := true
