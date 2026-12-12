ARCHS = arm64
STRIP = 0
override MODULESFLAGS :=
THEOS_LINKAGE_TYPE = static
TARGET = iphone:clang:latest:14.0
include $(THEOS)/makefiles/common.mk

LIBRARY_NAME = libExternalCore libXAccess
libExternalCore_FILES = app/Core.mm
libExternalCore_CFLAGS = -fobjc-arc -fno-modules
libExternalCore_CCFLAGS = -std=c++20
libExternalCore_LINKAGE_TYPE = static
libExternalCore_INSTALL = 0

libXAccess_FILES = app/Access.mm app/access/*.c app/access/*.m
libXAccess_CFLAGS = -fobjc-arc -fno-modules -Wno-unused-parameter -Wno-deprecated-declarations
libXAccess_CCFLAGS = -std=c++20
libXAccess_LINKAGE_TYPE = static
libXAccess_INSTALL = 0

APPLICATION_NAME = ExternalIOS
ExternalIOS_FILES = app/main.m app/UI.m app/Navigation.m
ExternalIOS_CFLAGS = -fobjc-arc -fno-modules
ExternalIOS_FRAMEWORKS = Foundation UIKit UniformTypeIdentifiers IOSurface
ExternalIOS_LIBRARIES = c++ z
ExternalIOS_LDFLAGS = $(THEOS_OBJ_DIR)/libExternalCore.a $(THEOS_OBJ_DIR)/libXAccess.a
ExternalIOS_CODESIGN_FLAGS = -Sentitlements.plist

include $(THEOS_MAKE_PATH)/library.mk
include $(THEOS_MAKE_PATH)/application.mk

ExternalIOS.all.application.variables: libExternalCore.all.library.variables libXAccess.all.library.variables
after-all::
	@mkdir -p sdk
	@cp "$(THEOS_OBJ_DIR)/libExternalCore.a" sdk/
	@cp app/Core.h sdk/
