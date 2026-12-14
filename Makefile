VERSION ?= $(shell tr -d '[:space:]' < VERSION)
APP_NAME := Mousecape

.PHONY: test release-artifacts verify project

project:
	cd Mousecape && xcodegen generate

test:
	swiftc -typecheck -sdk $(shell xcrun --show-sdk-path) -target arm64-apple-macos14.0 -import-objc-header Mousecape/Mousecape/Mousecape-Bridging-Header.h Mousecape/mousecloak/CursorImport.swift $(shell find Mousecape/Mousecape/SwiftUI -name '*.swift')

release-artifacts:
	./scripts/release-build.sh build "$(VERSION)"

verify:
	./scripts/release-build.sh verify "$(VERSION)"
