.PHONY: app install run test models

APP := .build/PTT.app
DEST := $(HOME)/Applications/PTT.app
SWIFT := xcrun --sdk macosx swift

app:
	$(SWIFT) build -c release --product PTT
	mkdir -p "$(APP)/Contents/MacOS"
	cp Info.plist "$(APP)/Contents/Info.plist"
	cp "$$($(SWIFT) build -c release --show-bin-path)/PTT" "$(APP)/Contents/MacOS/PTT"
	codesign --force --sign - "$(APP)"

install: app
	mkdir -p "$(HOME)/Applications"
	ditto "$(APP)" "$(DEST)"
	codesign --verify --strict "$(DEST)"

run: install
	open "$(DEST)"

test:
	$(SWIFT) test -c release --filter PTTTests

models:
	bash download-models.sh
