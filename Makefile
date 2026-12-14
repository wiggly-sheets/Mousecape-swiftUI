VERSION ?= $(shell tr -d '[:space:]' < VERSION)
APP_NAME := Mousecape

.PHONY: test release-artifacts verify

test:
	swift build --package-path Mousecape

release-artifacts:
	./scripts/release-build.sh build "$(VERSION)"

verify:
	./scripts/release-build.sh verify "$(VERSION)"
