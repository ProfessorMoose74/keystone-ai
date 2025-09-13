# Keystone AI Mobile Apps

This directory contains the mobile applications for Keystone AI.

## Structure

- `/ios` - Native iOS app (Swift/SwiftUI)
- `/android` - Native Android app (Kotlin/Compose)
- `/shared` - Shared logic and models

## Features

- **Voice Input/Output**: Speech-to-text questions, text-to-speech responses
- **Offline Functionality**: Local Gemma-4B model with cached core texts
- **Smart Routing**: Complex queries → Cloud models, Simple queries → Local model
- **Citation Drawer**: Mobile-friendly expandable source panel
- **Bookmark System**: Save important responses with searchable tags
- **Share Function**: Export conversations with citations intact

## Platform-Specific Features

### iOS
- Siri integration
- Shortcuts app compatibility
- Native performance optimizations

### Android
- Google Assistant integration
- Android Auto support
- Home screen widgets

### Both Platforms
- Dark/light modes
- Large text accessibility
- Offline sync

## Development Setup

### iOS
1. Install Xcode 15+
2. Open `ios/KeystoneAI.xcodeproj`
3. Configure development team and bundle identifier
4. Run on simulator or device

### Android
1. Install Android Studio
2. Open `android/` folder
3. Sync project with Gradle files
4. Run on emulator or device

## API Integration

Mobile apps connect to the FastAPI backend at:
- Development: `http://localhost:8000/api`
- Production: `https://api.keystoneai.com/api`

## Local Model Integration

The mobile apps include integration with Gemma-2-4B for offline functionality:
- Model is downloaded and cached on first run
- Simple queries are processed locally
- Complex queries route to cloud APIs
- Graceful fallback when offline