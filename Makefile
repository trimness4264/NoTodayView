THEOS ?= /home/leo/theos

# Universal rootless build: arm64 for A8-A11 and arm64e for A12 and newer.
ARCHS = arm64 arm64e
TARGET = iphone:clang:16.5:15.0
THEOS_PACKAGE_SCHEME = rootless

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = NoTodayView

NoTodayView_FILES = Tweak.xm
NoTodayView_CFLAGS = -fobjc-arc -fmodules-cache-path=$(CURDIR)/.theos/module-cache
NoTodayView_FRAMEWORKS = Foundation

include $(THEOS_MAKE_PATH)/tweak.mk

# Linux cannot emit Apple's modern arm64e ABI directly. When ALLEMANDE is
# supplied, convert the final merged dylib and re-sign it before staging.
ifneq ($(strip $(ALLEMANDE)),)
ifeq ($(THEOS_CURRENT_ARCH),)
after-NoTodayView-all::
	@echo "Converting NoTodayView to the modern arm64e ABI..."
	@$(ALLEMANDE) "$(THEOS_OBJ_DIR)/NoTodayView.dylib"
	@$(TARGET_CODESIGN) $(TARGET_CODESIGN_FLAGS) "$(THEOS_OBJ_DIR)/NoTodayView.dylib"
endif
endif
