# build the native client with the same small toolchain as the other apps

THEOS ?= $(error set THEOS=/path/to/theos)
TC ?= $(if $(ANILIBRIA_TC),$(ANILIBRIA_TC),$(THEOS)/toolchain/linux/iphone/bin)
SDK ?= $(if $(ANILIBRIA_SDK_V7),$(ANILIBRIA_SDK_V7),$(error set SDK=/path/to/iphoneos.sdk))
LDID ?= $(TC)/ldid

TRIPLE ?= arm-apple-darwin11
CC := $(TC)/clang -target $(TRIPLE) -B $(TC)
ARCH ?= -arch armv7 -miphoneos-version-min=5.0
CFLAGS := -fno-objc-arc -fblocks -Wall -Wextra -O2 $(ARCH) -isysroot $(SDK) -Iapp
LDFLAGS := $(ARCH) -isysroot $(SDK) \
           -framework UIKit -framework Foundation -framework CFNetwork \
           -framework CoreGraphics -framework CoreMedia -framework QuartzCore \
           -framework MediaPlayer -weak_framework AVFoundation

APP_SRC := app/app_main.m app/al_api.m app/al_library.m app/al_stream_proxy.m app/al_theme.m \
            app/catalog_vc.m app/title_vc.m app/library_vc.m app/watching_vc.m app/downloads_vc.m \
           app/settings_vc.m app/about_vc.m
ICON_SRC := app/icons/Icon.png app/icons/Icon@2x.png \
            app/icons/Icon-60.png app/icons/Icon-60@2x.png app/icons/Icon-60@3x.png \
            app/icons/Icon-72.png app/icons/Icon-72@2x.png \
            app/icons/Icon-76.png app/icons/Icon-76@2x.png \
            app/icons/Default.png app/icons/Default@2x.png \
            app/icons/Default-568h@2x.png app/icons/Default-Portrait.png \
            app/icons/Default-Portrait@2x.png app/icons/sqmrak.jpg \
            app/icons/player-previous.png app/icons/player-previous@2x.png \
            app/icons/player-next.png app/icons/player-next@2x.png \
            app/icons/player-play.png app/icons/player-play@2x.png \
            app/icons/player-pause.png app/icons/player-pause@2x.png
APP := build/Aniliberty.app
BIN ?= $(APP)/Aniliberty

.PHONY: all clean fat ipa

all: $(BIN)

$(BIN): $(APP_SRC) $(ICON_SRC) Info.plist app/app_common.h app/al_api.h \
        app/catalog_vc.h app/title_vc.h app/downloads_vc.h app/settings_vc.h app/about_vc.h \
         app/library_vc.h app/watching_vc.h app/al_library.h app/al_stream_proxy.h app/al_theme.h

	@mkdir -p $(APP) $(dir $(BIN))
	$(CC) $(CFLAGS) $(APP_SRC) -o $(BIN) $(LDFLAGS)
	$(LDID) -S $(BIN)
	cp Info.plist $(APP)/
	cp $(ICON_SRC) $(APP)/
	@echo "built $(BIN)"
	@$(TC)/otool -L $(BIN) | tail -n +2

fat:
	bash build_fat.sh

ipa:
	bash build_ipa.sh

clean:
	rm -rf build
