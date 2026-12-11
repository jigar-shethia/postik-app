plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.compose.compiler)
}

val swiftGeneratedJniLibsDir = layout.buildDirectory.dir("generated/jniLibs")
val swiftAbis = providers.gradleProperty("postik.swiftAbis").orElse("arm64-v8a,x86_64")

android {
    namespace = "com.postik.app"
    compileSdk = libs.versions.android.compileSdk.get().toInt()

    defaultConfig {
        applicationId = "com.postik.app"
        minSdk = libs.versions.android.minSdk.get().toInt()
        targetSdk = libs.versions.android.targetSdk.get().toInt()
        versionCode = 1
        versionName = "0.1.0"

        ndk {
            abiFilters.addAll(swiftAbis.get().split(",").map { it.trim() }.filter { it.isNotEmpty() })
        }
    }

    buildFeatures {
        compose = true
    }

    sourceSets {
        getByName("main") {
            jniLibs.srcDirs(swiftGeneratedJniLibsDir)
        }
    }
}

kotlin {
    jvmToolchain(17)
}

val buildSwiftAndroidDebug by tasks.registering(Exec::class) {
    group = "swift"
    description = "Cross-compiles Swift 6.3 PostikAndroidJNI for Android debug builds"
    inputs.files(fileTree("../shared/Sources"), file("../shared/Package.swift"))
    outputs.dir(swiftGeneratedJniLibsDir)
    commandLine(
        "bash",
        file("../shared/scripts/build-android.sh").absolutePath,
        "debug",
        swiftAbis.get(),
        swiftGeneratedJniLibsDir.get().asFile.absolutePath
    )
}

val buildSwiftAndroidRelease by tasks.registering(Exec::class) {
    group = "swift"
    description = "Cross-compiles Swift 6.3 PostikAndroidJNI for Android release builds"
    inputs.files(fileTree("../shared/Sources"), file("../shared/Package.swift"))
    outputs.dir(swiftGeneratedJniLibsDir)
    commandLine(
        "bash",
        file("../shared/scripts/build-android.sh").absolutePath,
        "release",
        swiftAbis.get(),
        swiftGeneratedJniLibsDir.get().asFile.absolutePath
    )
}

tasks.matching { it.name == "mergeDebugJniLibFolders" }.configureEach {
    dependsOn(buildSwiftAndroidDebug)
}

tasks.matching { it.name == "mergeReleaseJniLibFolders" }.configureEach {
    dependsOn(buildSwiftAndroidRelease)
}

dependencies {
    implementation(libs.kotlinx.coroutines.android)
    implementation(libs.androidx.activity.compose)
    implementation(platform(libs.androidx.compose.bom))
    implementation(libs.androidx.compose.ui)
    implementation(libs.androidx.compose.foundation)
    implementation(libs.androidx.compose.material3)
    implementation(libs.androidx.compose.ui.tooling.preview)
}
