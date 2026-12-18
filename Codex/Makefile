SHELL := /bin/bash
BUILD := build/Codex
APP := build/DerivedData/Build/Products/Release/Sermo.app
DIST := build/Distribution
DERIVED_DATA := build/DerivedData
XCODE = xcodebuild -project Sermo.xcodeproj -scheme Sermo -configuration Release \
         -derivedDataPath $(DERIVED_DATA) -clonedSourcePackagesDirPath build/SourcePackages \
         -destination 'platform=macOS,arch=arm64' -skipPackageUpdates -quiet
.PHONY: build install prepare project test test-audio test-local test-local-correct icon open-xcode run
.DEFAULT_GOAL := build

icon:
	mkdir -p $(BUILD) Codex/Resources/Finishes
	swift -module-cache-path $(BUILD)/Cache Codex/Scripts/Icon.swift
	swiftc -O -module-cache-path $(BUILD)/Cache Codex/Scripts/Finishes.swift -o $(BUILD)/finishes
	$(BUILD)/finishes
	iconutil -c icns $(BUILD)/Sermo.iconset -o Codex/Resources/Sermo.icns

prepare:
	bash Codex/Scripts/prepare.sh

project: prepare

open-xcode: prepare
	open Sermo.xcodeproj

run: install
	open "$(HOME)/Applications/Sermo.app"

build: prepare
	$(XCODE) build
	codesign --verify --deep --strict "$(APP)"

install: build
	bash Codex/Scripts/install.sh "$(APP)"

# Keep distributable builds separate from the developer-signed local install.
.PHONY: dmg
dmg: DERIVED_DATA := $(DIST)/DerivedData
dmg: prepare $(DIST)/tools/.ready
	$(XCODE) CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= ENABLE_HARDENED_RUNTIME=YES \
	    'OTHER_CFLAGS=$$(inherited) -ffile-prefix-map=$$(SRCROOT)=.' \
	    'OTHER_CPLUSPLUSFLAGS=$$(inherited) -ffile-prefix-map=$$(SRCROOT)=.' \
	    'OTHER_SWIFT_FLAGS=$$(inherited) -file-prefix-map $$(SRCROOT)=.' build
	swift -module-cache-path $(DIST)/Cache Codex/Scripts/Distribution/Background.swift
	$(DIST)/tools/bin/python Codex/Scripts/Distribution/package.py

$(DIST)/tools/.ready: Codex/Scripts/Distribution/requirements.txt
	python3 -m venv $(DIST)/tools
	$(DIST)/tools/bin/python -m pip install --only-binary=:all: --require-hashes -r $<
	touch $@

test:
	bash Codex/Tests/run.sh

.PHONY: test-menu
test-menu:
	mkdir -p $(BUILD)
	cp -R Codex/Resources/{en,es}.lproj $(BUILD)/
	swiftc -parse-as-library -module-cache-path $(BUILD)/Cache -warnings-as-errors \
	    Codex/Core/AppLanguage.swift Codex/UI/MenuShortcuts.swift Codex/Tests/MenuCheck.swift -o $(BUILD)/menu-check
	$(BUILD)/menu-check -appLanguage en -AppleLanguages '(es)'
	$(BUILD)/menu-check -appLanguage es -AppleLanguages '(en)'

.PHONY: test-clipboard
test-clipboard:
	mkdir -p $(BUILD)
	swiftc -parse-as-library -module-cache-path $(BUILD)/Cache -warnings-as-errors \
	    Codex/Core/{AppLanguage,Preferences}.swift Sermo/Core/PersonalDictionary.swift Sermo/System/{Permissions,TextInserter}.swift \
	    Codex/Tests/ClipboardCheck.swift -o $(BUILD)/clipboard-check
	$(BUILD)/clipboard-check

$(BUILD)/english.wav:
	mkdir -p $(BUILD)
	say -v Samantha -o "$(BUILD)/english.aiff" "This is a test of English dictation. See you at the office tomorrow at ten."
	afconvert -f WAVE -d LEI16@16000 -c 1 "$(BUILD)/english.aiff" "$(BUILD)/english.wav"

$(BUILD)/frase.wav:
	mkdir -p $(BUILD)
	say -v Mónica -o "$(BUILD)/frase.aiff" "Esta es una prueba de dictado en castellano. Mañana a las cinco nos vemos en la oficina."
	afconvert -f WAVE -d LEI16@16000 -c 1 "$(BUILD)/frase.aiff" "$(BUILD)/frase.wav"

test-audio: build $(BUILD)/frase.wav
	"$(APP)/Contents/MacOS/Sermo" --transcribe "$(BUILD)/frase.wav"

test-local: build $(BUILD)/english.wav $(BUILD)/frase.wav
	CODEX_HOME="$(CURDIR)/$(BUILD)/no-session" "$(APP)/Contents/MacOS/Sermo" --local "$(BUILD)/english.wav" -localLanguage en
	CODEX_HOME="$(CURDIR)/$(BUILD)/no-session" "$(APP)/Contents/MacOS/Sermo" --local "$(BUILD)/frase.wav" -localLanguage es

test-local-correct: build $(BUILD)/frase.wav
	CODEX_HOME="$(CURDIR)/$(BUILD)/no-session" "$(APP)/Contents/MacOS/Sermo" --local-correct "$(BUILD)/frase.wav" -localLanguage es

.PHONY: test-appearance
test-appearance:
	mkdir -p $(BUILD)
	swiftc -parse-as-library -module-cache-path $(BUILD)/Cache -warnings-as-errors \
	    Codex/Core/AppLanguage.swift Sermo/Core/AppState.swift Sermo/UI/Overlay/*.swift Codex/UI/{AppearancePane,AppearancePreview,DockIconPicker}.swift \
	    Codex/Tests/AppearanceCheck.swift -o $(BUILD)/appearance-check
	$(BUILD)/appearance-check

.PHONY: test-overlay
test-overlay:
	mkdir -p $(BUILD)
	swiftc -parse-as-library -module-cache-path $(BUILD)/Cache -warnings-as-errors \
	    Sermo/Core/{AppState,PersonalDictionary}.swift Sermo/UI/Overlay/*.swift Codex/Core/{AppLanguage,Preferences}.swift \
	    Codex/App/OverlaySettings.swift Codex/Tests/OverlayCheck.swift -o $(BUILD)/overlay-check
	$(BUILD)/overlay-check

.PHONY: test-live
test-live:
	mkdir -p $(BUILD)
	say -v Samantha -o "$(BUILD)/voice.aiff" "This is a test of English dictation. See you at the office tomorrow at ten."
	afconvert -f WAVE -d LEI16@48000 -c 1 "$(BUILD)/voice.aiff" "$(BUILD)/voice.wav"
	say -v Mónica -o "$(BUILD)/voz.aiff" "Esta es una prueba de dictado en castellano. Mañana a las cinco nos vemos en la oficina."
	afconvert -f WAVE -d LEI16@48000 -c 1 "$(BUILD)/voz.aiff" "$(BUILD)/voz.wav"
	swiftc -parse-as-library -module-cache-path $(BUILD)/Cache -warnings-as-errors \
	    Codex/Core/*.swift Sermo/Engines/ModelCatalog.swift Sermo/Core/PersonalDictionary.swift Sermo/System/Permissions.swift \
	    Codex/Tests/LiveCheck.swift -o $(BUILD)/live-check
	$(BUILD)/live-check

.PHONY: icons
icons: icon
	swift -module-cache-path $(BUILD)/Cache Codex/Scripts/Compare.swift
	ditto -c -k --norsrc --keepParent $(BUILD)/Iconos $(BUILD)/Sermo-Iconos.zip
