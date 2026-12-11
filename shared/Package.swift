// swift-tools-version: 6.2
// Using 6.2 so Xcode 26.3 (Swift 6.2.4) resolves the package natively while Swift 6.3+/6.4.3 builds Android.
import PackageDescription

let package = Package(
    name: "PostikShared",
    platforms: [
        .iOS(.v16),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "PostikShared",
            targets: ["PostikShared"]
        ),
        .library(
            name: "PostikAndroidJNI",
            type: .dynamic,
            targets: ["PostikAndroidJNI"]
        )
    ],
    targets: [
        .target(
            name: "PostikDomain"
        ),
        .target(
            name: "PostikDesignSystem"
        ),
        .target(
            name: "PostikStorage",
            dependencies: ["PostikDomain"]
        ),
        .target(
            name: "PostikNetwork",
            dependencies: ["PostikDomain", "PostikStorage"]
        ),
        .target(
            name: "PostikAuth",
            dependencies: ["PostikDomain", "PostikNetwork", "PostikStorage"]
        ),
        .target(
            name: "PostikShared",
            dependencies: [
                "PostikDomain",
                "PostikDesignSystem",
                "PostikStorage",
                "PostikNetwork",
                "PostikAuth"
            ]
        ),
        .target(
            name: "CPostikJNI",
            publicHeadersPath: "include"
        ),
        .target(
            name: "PostikAndroidJNI",
            dependencies: [
                "PostikShared",
                "CPostikJNI"
            ]
        ),
        .testTarget(
            name: "PostikSharedTests",
            dependencies: ["PostikShared"]
        )
    ]
)
