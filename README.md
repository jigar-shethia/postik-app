# Postik

Minimal Kotlin Multiplatform foundation for Android and iOS.

## Modules

- `shared`: Kotlin code shared across Android and iOS. It produces the `Shared` iOS framework.
- `androidApp`: minimal Android launcher that consumes the shared module.

## Prerequisites

- JDK 17
- Android SDK with API 36 installed (for Android builds)
- Xcode (when building the iOS framework on macOS)

## Commands

```sh
./gradlew :shared:allTests
./gradlew :androidApp:assembleDebug
./gradlew :shared:linkDebugFrameworkIosSimulatorArm64
```

The Android app intentionally has no UI toolkit dependency yet. Add Compose Multiplatform or native UI when the product direction is chosen.
