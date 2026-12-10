# Use full Xcode even if xcode-select points at the Command Line Tools.
export DEVELOPER_DIR ?= /Applications/Xcode.app/Contents/Developer

APP      := build/Build/Products/Release/RambleFlow.app
XCB      := xcodebuild -project RambleFlow.xcodeproj -derivedDataPath build -destination 'platform=macOS,arch=arm64' -quiet
UNSIGNED := CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=

.PHONY: build run install test test-integration compile project team logs quit clean

project:
	@mkdir -p build
	@xcodegen generate --quiet

Config/Local.xcconfig:
	@Scripts/write-team.sh

team:               ## (Re)write Config/Local.xcconfig from your signing certificate
	@Scripts/write-team.sh

build: Config/Local.xcconfig project
	$(XCB) -scheme RambleFlow -configuration Release build
	@Scripts/check-bundle.sh "$(APP)"

compile: project    ## Compile check with ad-hoc signing (permissions will not stick)
	$(XCB) -scheme RambleFlow -configuration Release $(UNSIGNED) build
	@Scripts/check-bundle.sh "$(APP)"

quit:
	@pkill -x RambleFlow && sleep 0.5 || true

# `open`, not the raw binary: otherwise macOS attributes permissions to your terminal.
run: build quit
	open "$(APP)"

install: build quit
	rm -rf /Applications/RambleFlow.app
	ditto "$(APP)" /Applications/RambleFlow.app
	open /Applications/RambleFlow.app

test: project
	$(subst -quiet,,$(XCB)) -scheme RambleCoreTests test 2>&1 | Scripts/test-summary.sh

test-integration: project  ## Also runs real Whisper transcription (downloads base.en once)
	TEST_RUNNER_RAMBLE_INTEGRATION=1 $(subst -quiet,,$(XCB)) -scheme RambleCoreTests test 2>&1 | Scripts/test-summary.sh

logs:
	log stream --level info --predicate 'subsystem == "com.jasonskinner.ramble-flow"'

clean:
	rm -rf build RambleFlow.xcodeproj
