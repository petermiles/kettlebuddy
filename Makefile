APP      := KettlebellCoach
BUNDLE   := build/$(APP).app
LABEL    := com.petekincaid.kettlebellcoach
AGENT    := $(HOME)/Library/LaunchAgents/$(LABEL).plist
DEST     := $(HOME)/Applications/$(APP).app
UID      := $(shell id -u)

.PHONY: build app install uninstall run snack

build:
	swift build -c release

app: build
	rm -rf $(BUNDLE)
	mkdir -p $(BUNDLE)/Contents/MacOS $(BUNDLE)/Contents/Resources
	cp support/AppIcon.icns $(BUNDLE)/Contents/Resources/AppIcon.icns
	cp .build/release/$(APP) $(BUNDLE)/Contents/MacOS/$(APP)
	cp support/Info.plist $(BUNDLE)/Contents/Info.plist
	codesign --force --sign - $(BUNDLE)

install: app
	-launchctl bootout gui/$(UID)/$(LABEL) 2>/dev/null
	rm -rf $(DEST)
	mkdir -p $(HOME)/Applications $(HOME)/Library/LaunchAgents
	cp -R $(BUNDLE) $(DEST)
	sed "s#__APP__#$(DEST)/Contents/MacOS/$(APP)#" support/launchagent.plist > $(AGENT)
	launchctl bootstrap gui/$(UID) $(AGENT)
	@echo "Installed. It starts at login; look for the kettlebell in the menu bar."

uninstall:
	-launchctl bootout gui/$(UID)/$(LABEL) 2>/dev/null
	rm -f $(AGENT)
	rm -rf $(DEST)

# Try a snack without waiting for the schedule: make snack S=SA  (add ARGS=--swings for week-3+ versions)
snack: build
	.build/release/$(APP) --snack $(or $(S),SA) $(ARGS)
