#!/bin/bash

# Keystone AI iOS Build Script
# This script builds the iOS app for different deployment targets

set -e  # Exit on error

# Configuration
PROJECT_NAME="KeystoneAI"
SCHEME_NAME="KeystoneAI"
BUNDLE_ID="com.keystoneai.app"
APP_NAME="Keystone AI"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check prerequisites
check_prerequisites() {
    log_info "Checking prerequisites..."

    # Check if Xcode is installed
    if ! command -v xcodebuild &> /dev/null; then
        log_error "Xcode is not installed or xcodebuild is not in PATH"
        exit 1
    fi

    # Check Xcode version
    XCODE_VERSION=$(xcodebuild -version | head -n1 | cut -d' ' -f2)
    log_info "Found Xcode version: $XCODE_VERSION"

    # Check if project file exists
    if [ ! -f "${PROJECT_NAME}.xcodeproj/project.pbxproj" ]; then
        log_error "Project file not found: ${PROJECT_NAME}.xcodeproj"
        exit 1
    fi

    log_success "Prerequisites check passed"
}

# Clean build directory
clean_build() {
    log_info "Cleaning build directory..."
    xcodebuild clean -project "${PROJECT_NAME}.xcodeproj" -scheme "$SCHEME_NAME"
    rm -rf build/
    mkdir -p build
    log_success "Build directory cleaned"
}

# Build for simulator
build_simulator() {
    log_info "Building for iOS Simulator..."

    xcodebuild \
        -project "${PROJECT_NAME}.xcodeproj" \
        -scheme "$SCHEME_NAME" \
        -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=latest' \
        -configuration Debug \
        -derivedDataPath build \
        build

    log_success "Simulator build completed"
}

# Build for device (Debug)
build_device_debug() {
    log_info "Building for iOS Device (Debug)..."

    xcodebuild \
        -project "${PROJECT_NAME}.xcodeproj" \
        -scheme "$SCHEME_NAME" \
        -destination 'generic/platform=iOS' \
        -configuration Debug \
        -derivedDataPath build \
        build

    log_success "Device debug build completed"
}

# Build for device (Release)
build_device_release() {
    log_info "Building for iOS Device (Release)..."

    xcodebuild \
        -project "${PROJECT_NAME}.xcodeproj" \
        -scheme "$SCHEME_NAME" \
        -destination 'generic/platform=iOS' \
        -configuration Release \
        -derivedDataPath build \
        build

    log_success "Device release build completed"
}

# Archive for App Store
build_archive() {
    log_info "Creating archive for App Store..."

    # Create archive
    xcodebuild \
        -project "${PROJECT_NAME}.xcodeproj" \
        -scheme "$SCHEME_NAME" \
        -destination 'generic/platform=iOS' \
        -configuration Release \
        -derivedDataPath build \
        archive \
        -archivePath "build/${PROJECT_NAME}.xcarchive"

    log_success "Archive created successfully"

    # Export IPA
    log_info "Exporting IPA..."

    # Create export options plist
    cat > build/ExportOptions.plist << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>destination</key>
    <string>export</string>
    <key>method</key>
    <string>app-store</string>
    <key>teamID</key>
    <string>\${TEAM_ID}</string>
    <key>uploadBitcode</key>
    <false/>
    <key>uploadSymbols</key>
    <true/>
    <key>compileBitcode</key>
    <false/>
</dict>
</plist>
EOF

    xcodebuild \
        -exportArchive \
        -archivePath "build/${PROJECT_NAME}.xcarchive" \
        -exportPath build \
        -exportOptionsPlist build/ExportOptions.plist

    log_success "IPA exported to build/ directory"
}

# Build for TestFlight
build_testflight() {
    log_info "Building for TestFlight..."

    # Create archive
    xcodebuild \
        -project "${PROJECT_NAME}.xcodeproj" \
        -scheme "$SCHEME_NAME" \
        -destination 'generic/platform=iOS' \
        -configuration Release \
        -derivedDataPath build \
        archive \
        -archivePath "build/${PROJECT_NAME}-TestFlight.xcarchive"

    # Create TestFlight export options
    cat > build/TestFlightExportOptions.plist << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>destination</key>
    <string>export</string>
    <key>method</key>
    <string>app-store</string>
    <key>teamID</key>
    <string>\${TEAM_ID}</string>
    <key>testFlightInternalTestingOnly</key>
    <false/>
    <key>uploadBitcode</key>
    <false/>
    <key>uploadSymbols</key>
    <true/>
</dict>
</plist>
EOF

    xcodebuild \
        -exportArchive \
        -archivePath "build/${PROJECT_NAME}-TestFlight.xcarchive" \
        -exportPath build/TestFlight \
        -exportOptionsPlist build/TestFlightExportOptions.plist

    log_success "TestFlight build completed"
}

# Upload to App Store Connect
upload_to_app_store() {
    log_info "Uploading to App Store Connect..."

    if [ ! -f "build/${APP_NAME}.ipa" ]; then
        log_error "IPA file not found. Run build_archive first."
        exit 1
    fi

    # Upload using altool (requires App Store Connect API key)
    xcrun altool \
        --upload-app \
        --type ios \
        --file "build/${APP_NAME}.ipa" \
        --apiKey "${API_KEY}" \
        --apiIssuer "${API_ISSUER}"

    log_success "Upload to App Store Connect completed"
}

# Run tests
run_tests() {
    log_info "Running tests..."

    xcodebuild test \
        -project "${PROJECT_NAME}.xcodeproj" \
        -scheme "$SCHEME_NAME" \
        -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=latest' \
        -derivedDataPath build

    log_success "Tests completed"
}

# Generate documentation
generate_docs() {
    log_info "Generating documentation..."

    if command -v jazzy &> /dev/null; then
        jazzy \
            --clean \
            --author "Keystone AI Team" \
            --author_url "https://keystoneai.com" \
            --github_url "https://github.com/your-org/keystone-ai" \
            --module-version "1.0" \
            --xcodebuild-arguments -project,"${PROJECT_NAME}.xcodeproj",-scheme,"$SCHEME_NAME" \
            --output docs

        log_success "Documentation generated in docs/ directory"
    else
        log_warning "Jazzy not found. Install with: gem install jazzy"
    fi
}

# Main script logic
case "$1" in
    "simulator")
        check_prerequisites
        clean_build
        build_simulator
        ;;
    "device-debug")
        check_prerequisites
        clean_build
        build_device_debug
        ;;
    "device-release")
        check_prerequisites
        clean_build
        build_device_release
        ;;
    "archive")
        check_prerequisites
        clean_build
        build_archive
        ;;
    "testflight")
        check_prerequisites
        clean_build
        build_testflight
        ;;
    "upload")
        upload_to_app_store
        ;;
    "test")
        check_prerequisites
        run_tests
        ;;
    "docs")
        generate_docs
        ;;
    "all")
        check_prerequisites
        clean_build
        run_tests
        build_device_release
        build_archive
        generate_docs
        ;;
    *)
        echo "Usage: $0 {simulator|device-debug|device-release|archive|testflight|upload|test|docs|all}"
        echo ""
        echo "Commands:"
        echo "  simulator      - Build for iOS Simulator"
        echo "  device-debug   - Build debug version for device"
        echo "  device-release - Build release version for device"
        echo "  archive        - Create archive and IPA for App Store"
        echo "  testflight     - Build for TestFlight"
        echo "  upload         - Upload IPA to App Store Connect"
        echo "  test           - Run unit tests"
        echo "  docs           - Generate documentation"
        echo "  all            - Run tests, build release, and generate docs"
        echo ""
        echo "Environment Variables:"
        echo "  TEAM_ID        - Apple Developer Team ID"
        echo "  API_KEY        - App Store Connect API Key ID"
        echo "  API_ISSUER     - App Store Connect API Issuer ID"
        exit 1
        ;;
esac

log_success "Build script completed successfully!"