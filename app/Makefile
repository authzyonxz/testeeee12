# External iOS — Theos application (SEM jailbreak, acesso herdado do 3106)
# Build:  make package  (requer Theos + SDK iOS; macOS/Linux)
# Assinatura: AltStore/SideStore/Sideloadly (App Group obrigatório p/ iOS 26.7+/27)

export TARGET = app:clang
export ARCHS = arm64 arm64e
export TARGET_IPHONEOS_DEPLOYMENT_VERSION = 17.0
export ADDITIONAL_OBJCFLAGS = -Wno-unused-parameter

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = ExternaliOS

ExternaliOS_FILES = $(wildcard Sources/*.mm) \
	$(wildcard Sources/*.m) \
	$(wildcard Sources/access/*.c) \
	$(wildcard Sources/access/*.m)

ExternaliOS_FRAMEWORKS = UIKit Foundation CFNetwork Security IOSurface
ExternaliOS_PRIVATE_FRAMEWORKS = MobileContainerManager
ExternaliOS_LIBRARIES = z
ExternaliOS_RESOURCE_DIRS = Resources
ExternaliOS_CODESIGN_FLAGS = -Sentitlements.plist

include $(THEOS_MAKE_PATH)/application.mk
