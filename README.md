# Postik

Cross-platform Swift 6.3 shared core for Android and iOS.

## Structure

- `shared/`: Swift package (`PostikShared` for iOS/macOS and `PostikAndroidJNI` dynamic `.so` + JNI bridge for Android)
  - `PostikDomain`: Shared result/error types, `UseCase` contract, and domain models (`User`, `PhoneNumber`, `OtpCode`)
  - `PostikDesignSystem`: Platform-agnostic color tokens and layout metrics
  - `PostikStorage`: `SecureTokenStorage` contract, `InMemoryTokenStorage`, `KeychainTokenStorage` (iOS/macOS), and `BridgedTokenStorage` (Android Keystore bridge)
  - `PostikNetwork`: Environment URLs, `URLSessionHTTPClient` (`Foundation` / `FoundationNetworking`), and single-flight 401 `AuthenticatedHTTPClient`
  - `PostikAuth`: Auth DTOs, `AuthRepositoryImpl`, use cases, and UDF stores (`LoginStore`, `OtpStore`, `RegisterStore`)
  - `PostikShared`: Umbrella module and `PostikContainer` imported by `iosApp`
  - `CPostikJNI` & `PostikAndroidJNI`: C/JNI shim and `@_cdecl` exports for Android
- `androidApp/`: Kotlin + Jetpack Compose Android app consuming `PostikAndroidJNI` via `PostikSwiftBridge`
- `iosApp/`: SwiftUI Xcode project consuming `shared` (`PostikShared`) as a local Swift package

> Note: `shared/Package.swift` declares `swift-tools-version: 6.2` so Xcode 26.3's embedded SwiftPM resolves `iosApp` natively, while Android cross-compilation runs with Swift 6.3+ / 6.4.3 and the Swift Android SDK.

## Prerequisites

- Swift 6.3+ (installed via `swiftly`, e.g. Swift 6.4.3)
- Official Swift Android SDK (`swift sdk list`) linked against Android NDK r27+ (e.g. NDK r30)
- JDK 17 or 21 (e.g. Android Studio JBR) and Android SDK (API 35)
- Xcode (for `iosApp` builds on macOS)

## Commands

Run Swift unit tests:

```sh
swift test --package-path shared
```

Build the Android debug APK (cross-compiles Swift for `arm64-v8a` and `x86_64`, stages `jniLibs`, and packages the APK):

```sh
./gradlew :androidApp:assembleDebug
# Optional: restrict ABIs for faster local builds
./gradlew :androidApp:assembleDebug -Ppostik.swiftAbis=arm64-v8a
```

Build the iOS app for Simulator:

```sh
xcodebuild -project iosApp/iosApp.xcodeproj -scheme iosApp -destination "generic/platform=iOS Simulator" CODE_SIGNING_ALLOWED=NO build
```

## Documentation

- [How Android Uses the Shared Swift Core](docs/ANDROID_SHARED_SWIFT_BRIDGE.md)
- [Swift Auth & Login Stories](docs/SWIFT_AUTH_AND_LOGIN_STORIES.md)
