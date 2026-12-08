# CometChat UI Kit for iOS

This repository holds the CometChat UI Kit for iOS (Swift package `CometChatUIKitSwift`, branch `v5`) and
its three sample apps. App developers install the kit with Swift Package Manager. README.md is for people
who install the kit; this file is for coding agents and people who change this repository.

Releases are published to this repository from CometChat's internal source by an automated pipeline. A
change merged here is overwritten by the next release unless a maintainer carries it upstream, so small
fixes are welcome as pull requests and larger changes should start with an issue.

## Commands
- Toolchain: iOS deployment target 15.1 (`Package.swift`, `project.yml`); Swift 5.9 language mode for the
  sample apps (`project.yml`); the CI workflow selects Xcode 17 on a `macos-15` runner
  (`.github/workflows/ci.yml`). README.md says Xcode 15 or later; that is not enforced by any file here.
- What you can build here: the kit itself is NOT built from this repository. The root `Package.swift`
  declares the `CometChatUIKitSwift` product as a prebuilt binary (`.binaryTarget` pointing at a hosted
  xcframework zip with a checksum) plus a small wrapper target in `Sources/CometChatUIKitSwiftDependencies`
  that pulls in `CometChatSDK` and `CometChatCardsSwift`. The Swift files under `CometChatUIKitSwift/` are
  the kit's source for reading, but no target in `Package.swift`, `project.yml` or
  `CometChatUIKitSwift.xcodeproj` compiles them, so editing them does not change what the sample apps run.
- Generate the Xcode project (needs XcodeGen, `brew install xcodegen`): `xcodegen generate`
- Build a sample app against the released binary (this is what CI runs, for each scheme `SampleApp`,
  `AISampleApp`, `SampleAppPushNotificationAPNs`):
  `xcodebuild -project CometChatUIKitSwift.xcodeproj -scheme SampleApp -sdk iphonesimulator -destination "generic/platform=iOS Simulator" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build`
- Unit tests: none in this repository. UI tests: the `SampleAppUITests` target (`SampleApp/E2ETests`) is
  XCUITest against a live CometChat app; setup is in `SampleApp/E2ETests/README.md`. Run it only with your own
  CometChat app credentials.
- The check a pull request must pass: the `CI` workflow in `.github/workflows/ci.yml` (regenerate the project,
  verify the `Package.swift` binary checksum against the hosted zip, build the three sample apps).
- Lint and format: no SwiftLint, SwiftFormat or commitlint configuration exists in this repository.

## Layout
- `Package.swift`: the SPM manifest consumers resolve (product `CometChatUIKitSwift`).
- `Sources/CometChatUIKitSwiftDependencies/`: the wrapper target (`Exports.swift`).
- `CometChatUIKitSwift/`: kit source for reference (`Components/`, `Theming/`, `Extensions/`, resources,
  `.docc` catalog) and a local `Package.swift` that `project.yml` uses.
- `SampleApp/`: full sample app, with `E2ETests/`. `AISampleApp/`: AI agents sample.
  `SampleAppPushNotificationAPNs/`: APNs push and VoIP sample. Each has its own README.md.
- `project.yml` and `CometChatUIKitSwift.xcodeproj/`: the project definition and the project XcodeGen
  produces from it.
- `screenshots/`, `CHANGELOG.md`, `THIRD-PARTY-NOTICES.md`.

## Conventions
- Follow the style of the surrounding Swift code; no linter config is enforced here.
- The public API is whatever the released binary exposes; do not rename or remove public symbols.
- Commit messages: Conventional Commits, `type(scope): summary` (for example `fix(sample-app): correct
  message list scroll`).
- Branch names (lowercase kebab-case, only hyphens as special characters):
  - CometChat team: `feature/<name>`, `docs/<name>`, `release/<version>`, `chore/<task>`, `hotfix/<issue>`
  - Community contributors: `fix/<description>`, `docs/<description>`, `community/<description>`
- Sample app credentials live in each app's `AppConstants.swift` (`APP_ID`, `AUTH_KEY`, `REGION`), which
  ship as `XXXXXXXXX` placeholders.

## Boundaries
- **Always:** build the sample apps with the command above before opening a PR and report the exit code;
  keep sample-app changes working against the released binary; update CHANGELOG.md for user-visible
  changes; take CometChat behaviour from the docs
  (https://www.cometchat.com/docs/ui-kit/ios/overview) or the code, never from memory; when a command or
  path in this file changes, update this file in the same PR.
- **Ask first:** public API changes or breaking changes, new dependencies or changes to dependency
  versions in `Package.swift`/`project.yml`, version bumps, changes to `.github/workflows/`, `Package.swift`
  or `project.yml`, and changes to how the sample apps read credentials.
- **Never:**
  - Commit App IDs, auth keys, REST keys or tokens; keep the `AppConstants.swift` placeholders. Not enforced
    by a check.
  - Hand-edit generated or release-owned files: `CometChatUIKitSwift.xcodeproj/` (generated from
    `project.yml`), the binary `url` and `checksum` in `Package.swift`, and `.github/workflows/ci.yml`
    (its header says it is emitted by the release process). CI checks only that the checksum matches the
    hosted zip.
  - Bump the version or publish a release. Not enforced by a check.
  - Commit with `--no-verify`. This repository has no git hooks, so nothing enforces it.

## More context
- README.md, CONTRIBUTING.md, CHANGELOG.md, SECURITY.md, CODE_OF_CONDUCT.md.
- Docs for this kit: https://www.cometchat.com/docs/ui-kit/ios/overview
- https://www.cometchat.com/docs/agent-skills has the CometChat skills that help agents integrate the kit
  into an app; this file is about changing the kit repository itself.
