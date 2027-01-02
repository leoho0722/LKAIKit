// swift-tools-version: 6.2
import PackageDescription

// 只供驗證的使用者程式：和 App 一樣只依賴 LKAIKit 這個 product，只用得到公開 API
let package = Package(
    name: "LKAIKitConsumer",
    platforms: [.macOS(.v26)],
    dependencies: [
        .package(name: "LKAIKit", path: Context.environment["LKAIKIT_PATH"] ?? "../../../.."),
    ],
    targets: [
        .executableTarget(
            name: "LKAIKitConsumer",
            dependencies: [.product(name: "LKAIKit", package: "LKAIKit")]
        ),
    ],
    swiftLanguageModes: [.v6]
)
