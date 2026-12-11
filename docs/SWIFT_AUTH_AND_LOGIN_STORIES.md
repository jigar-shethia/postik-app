# Postik Swift App — Authentication & Login Implementation Stories

This document defines the step-by-step engineering stories to build the **Phone-First OTP Authentication & Onboarding flow** using the **Swift 6.3 shared core (`shared/`)**, **SwiftUI** on iOS (`iosApp/`), and **Jetpack Compose + JNI (`PostikAndroidJNI`)** on Android (`androidApp/`), connecting with our FastAPI + PostgreSQL + Redis backend.

---

## 📋 Story Index

- **STORY-SWIFT-01:** Base Setup — Multi-Target Swift Package (`shared/Package.swift`), Android JNI Gradle Pipeline & iOS SPM Wiring
- **STORY-SWIFT-02:** Design System — `PostikDesignSystem` Tokens & Native Penpot UI Components (SwiftUI & Jetpack Compose)
- **STORY-SWIFT-03:** Cross-Platform Secure Token Storage (`PostikStorage` + iOS Keychain & Android Keystore/EncryptedPrefs)
- **STORY-SWIFT-04:** Swift Network Engine (`PostikNetwork` via `URLSession` / `FoundationNetworking`) & Error Mapping
- **STORY-SWIFT-05:** Auth Feature Data Layer — `Codable` DTOs, `AuthRemoteDataSource` & `AuthRepositoryImpl`
- **STORY-SWIFT-06:** Auth Feature Domain Layer — Value Models, E.164 Validation & Single-Responsibility Use Cases
- **STORY-SWIFT-07:** Shared Presentation State & JNI Bridge — `LoginStore` / `OtpStore` (UDF) & `PostikAndroidJNI` Exports
- **STORY-SWIFT-08:** Login Screen UI — Penpot `3.0 Screen — Login` on iOS (SwiftUI) & Android (Jetpack Compose)
- **STORY-SWIFT-09:** OTP Verification Screen UI — Penpot `3.0b Screen — OTP Verification` (6-Pin Input, Cooldown, Keypad) on iOS & Android
- **STORY-SWIFT-10:** Registration Screen, Navigation Architecture & Flow Branching (New User vs Existing User)
- **STORY-SWIFT-11:** Bearer Token Injection, Automatic 401 Token Refresh & Session Expiry Handling
- **STORY-SWIFT-12:** Automated Swift Testing (`swift test`) & Platform Integration Verification Suite
