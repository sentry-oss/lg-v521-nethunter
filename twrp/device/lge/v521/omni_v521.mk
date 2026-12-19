# TWRP product for the LG G Pad X 8.0 (T-Mobile), v521.
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base.mk)
$(call inherit-product, vendor/omni/config/common.mk)

# The LineageOS 14.1 installer accepts ro.product.device "v521" or "b3".
PRODUCT_DEVICE := v521
PRODUCT_NAME := omni_v521
PRODUCT_BRAND := lge
PRODUCT_MODEL := LG-V521
PRODUCT_MANUFACTURER := LGE
