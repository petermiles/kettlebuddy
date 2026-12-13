APP      := KettlebellCoach
# The app's name in Finder and the Dock. The executable, bundle id and data folder keep the original
# KettlebellCoach name so existing logs and the login item carry over.
NAME     := KettlebellBuddy
BUNDLE   := build/$(NAME).app
LABEL    := com.petekincaid.kettlebellcoach
AGENT    := $(HOME)/Library/LaunchAgents/$(LABEL).plist
DEST     := $(HOME)/Applications/$(NAME).app
UID      := $(shell id -u)

.PHONY: build app install uninstall run session dmg release web

# `make dmg UNIVERSAL=1 VERSION=1.2.0` builds a universal download: one release build per architecture, joined with
# lipo (`swift build --arch a --arch b` needs Xcode's xcbuild; this works with just the Command Line Tools).
UNIVERSAL ?=
VERSION   ?= 1.0
BIN = $(shell swift build -c release --show-bin-path)
EXE = $(if $(UNIVERSAL),build/universal/$(APP),$(BIN)/$(APP))

build:
ifeq ($(UNIVERSAL),)
	swift build -c release
else
	swift build -c release --triple arm64-apple-macosx14.0
	swift build -c release --triple x86_64-apple-macosx14.0
	mkdir -p build/universal
	lipo -create -output build/universal/$(APP) \
		.build/arm64-apple-macosx/release/$(APP) .build/x86_64-apple-macosx/release/$(APP)
endif

app: build
	rm -rf $(BUNDLE)
	mkdir -p $(BUNDLE)/Contents/MacOS $(BUNDLE)/Contents/Resources
	cp support/AppIcon.icns $(BUNDLE)/Contents/Resources/AppIcon.icns
	cp Sources/KettlebellCoach/Resources/AlbertSans.ttf $(BUNDLE)/Contents/Resources/AlbertSans.ttf
	cp $(EXE) $(BUNDLE)/Contents/MacOS/$(APP)
	cp support/Info.plist $(BUNDLE)/Contents/Info.plist
	plutil -replace CFBundleShortVersionString -string $(VERSION) $(BUNDLE)/Contents/Info.plist
	codesign --force --sign - $(BUNDLE)

# Drag-to-Applications disk image in build/.
dmg: app
	rm -rf build/dmg build/$(NAME)-$(VERSION).dmg
	mkdir -p build/dmg
	cp -R $(BUNDLE) "build/dmg/Kettlebell Buddy.app"
	ln -s /Applications build/dmg/Applications
	hdiutil create -volname "Kettlebell Buddy" -srcfolder build/dmg -ov -format UDZO build/$(NAME)-$(VERSION).dmg

# `make release VERSION=1.4.0` builds the universal disk image and publishes it as GitHub release v1.4.0.
# Downloaded copies install it on their own within a few hours (Services/Updater.swift looks for this dmg name).
release:
	@test "$(VERSION)" != "1.0" || { echo "Set VERSION, e.g. make release VERSION=1.4.0"; exit 1; }
	$(MAKE) dmg UNIVERSAL=1 VERSION=$(VERSION)
	gh release create v$(VERSION) build/$(NAME)-$(VERSION).dmg --title "Kettlebell Buddy $(VERSION)" --generate-notes

install: app
	-launchctl bootout gui/$(UID)/$(LABEL) 2>/dev/null
	rm -rf $(DEST) $(HOME)/Applications/$(APP).app
	mkdir -p $(HOME)/Applications $(HOME)/Library/LaunchAgents
	cp -R $(BUNDLE) $(DEST)
	sed "s#__APP__#$(DEST)/Contents/MacOS/$(APP)#" support/launchagent.plist > $(AGENT)
	launchctl bootstrap gui/$(UID) $(AGENT)
	@echo "Installed. It starts at login; look for the kettlebell in the menu bar."

uninstall:
	-launchctl bootout gui/$(UID)/$(LABEL) 2>/dev/null
	rm -f $(AGENT)
	rm -rf $(DEST) $(HOME)/Applications/$(APP).app

# Try a session without waiting for the schedule: make session S=SA  (add ARGS=--swings for week-3+ versions)
session: build
	.build/release/$(APP) --session $(or $(S),SA) $(ARGS)

# The web app (web/, served by GitHub Pages from docs/app): re-export the library and mannequin motion from the Swift
# sources, check the web port plans exactly like the Swift program, then build into docs/app. Needs bun.
web:
	cd web && bun install --frozen-lockfile && bun run export && bun run parity && bun run build
