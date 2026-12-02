// swift-tools-version:6.0
import PackageDescription

// What every app in Apps/ shares: the splash, the app-credentials and sign-in screens (v5's
// ChangeAppCredentialsVC and LoginWithUidVC, the sample users from sampledata.json), the
// Secrets.xcconfig credentials and the flow between them. It builds on its own — the sample apps
// are mirrored publicly with it — so it needs only the Kit's Core, never a toolkit: an app of
// either toolkit links it.
//
// The Kit by its local path here. `name:` because a path package's identity is its folder's
// name, which differs between checkouts and worktrees.
let package = Package(
    name: "AppSupport",
    defaultLocalization: "en",
    platforms: [.iOS(.v18)],
    products: [.library(name: "AppSupport", targets: ["AppSupport"])],
    dependencies: [
        .package(name: "CometChatUIKit", path: "../.."),
        // Same package and floor as the Kit's own dependency, so it resolves to one copy.
        .package(url: "https://github.com/cometchat/chat-sdk-ios.git", from: "4.1.9"),
    ],
    targets: [
        // The apps' own strings (the iPad split's welcome screen) in the Kit's 19 locales.
        .target(name: "AppSupport", dependencies: [
            .product(name: "CometChatCore", package: "CometChatUIKit"),
            .product(name: "CometChatSDK", package: "chat-sdk-ios"),
        ], resources: [.process("Resources")]),
        // The split-screen pieces and the strings (scripts/ci-local.sh `apps`, test-layers-v6.yml `apps-build`).
        .testTarget(name: "AppSupportTests", dependencies: ["AppSupport"]),
    ]
)
