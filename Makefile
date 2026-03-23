.PHONY: build test run clean xcode

# Build the SidelineCore library
build:
	swift build

# Run all unit tests
test:
	swift test

# Build the full Xcode app
app:
	xcodebuild -project Sideline.xcodeproj -scheme Sideline -configuration Debug build

# Open in Xcode
xcode:
	open Sideline.xcodeproj

# Run the built app
run: app
	open "$$(xcodebuild -project Sideline.xcodeproj -scheme Sideline -configuration Debug -showBuildSettings 2>/dev/null | grep -m1 'BUILT_PRODUCTS_DIR' | awk '{print $$NF}')/Sideline.app"

# Regenerate Xcode project from project.yml
generate:
	xcodegen generate

# Clean build artifacts
clean:
	swift package clean
	xcodebuild -project Sideline.xcodeproj -scheme Sideline clean 2>/dev/null || true
	rm -rf .build/
