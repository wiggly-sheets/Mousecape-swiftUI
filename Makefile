VERSION ?= $(shell tr -d '[:space:]' < VERSION)
APP_NAME := Mousecape
INSTALL_DIR ?= /Applications

.PHONY: test release-artifacts verify install

test:
	swift build --package-path Mousecape

release-artifacts:
	./scripts/release-build.sh build "$(VERSION)"

verify:
	./scripts/release-build.sh verify "$(VERSION)"

install:
	INSTALL_DIR="$(INSTALL_DIR)" ./scripts/release-build.sh install "$(VERSION)"
