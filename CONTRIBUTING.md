# Contributing to CometChat UI Kit for iOS

Thank you for taking the time to contribute. Bug reports, fixes and documentation improvements are all welcome.

Releases are published to this repository from CometChat's internal source by an automated pipeline. A
change merged here is overwritten by the next release unless a maintainer carries it upstream, so small
fixes are welcome as pull requests and larger changes should start with an issue.

## Reporting issues

Use [GitHub issues](https://github.com/cometchat/cometchat-uikit-ios/issues) and the bug report template.
Please include:

- the UI Kit version and how you installed it (Swift Package Manager)
- the iOS version, device or simulator, and Xcode version
- steps to reproduce, what you expected and what happened
- relevant logs or screenshots, with App IDs, Auth Keys, REST API keys, auth tokens and user data removed

Do not report security problems in a public issue; follow [SECURITY.md](SECURITY.md) instead.

## Submitting changes

1. Fork the repository.
2. Create a branch from `v5` (see Branch naming below), for example `fix/message-list-scroll`.
3. Make your change. Note that the UI Kit itself ships as a prebuilt binary (see AGENTS.md), so most
   changes here are to the sample apps, documentation or project files.
4. Run the checks: generate the project with `xcodegen generate`, then build the sample app you changed
   with `xcodebuild -project CometChatUIKitSwift.xcodeproj -scheme SampleApp -sdk iphonesimulator -destination "generic/platform=iOS Simulator" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build`
   (schemes: `SampleApp`, `AISampleApp`, `SampleAppPushNotificationAPNs`). The `CI` workflow runs the same
   builds on every pull request.
5. Commit with a clear message in [Conventional Commits](https://www.conventionalcommits.org/) form,
   `type(scope): summary`, for example `fix(sample-app): correct message list scroll`.
6. Push to your fork.
7. Open a pull request against `v5`.

## Branch naming

- CometChat team: `feature/<name>`, `docs/<name>`, `release/<version>`, `chore/<task>`, `hotfix/<issue>`
- Community contributors: `fix/<description>`, `docs/<description>`, `community/<description>`

`feature/`, `release/`, `chore/` and `hotfix/` are for CometChat organization members. Use lowercase
kebab-case with no special characters except hyphens, for example `fix/conversation-list-crash` or
`docs/readme-links`.

## Pull request checklist

- The sample apps build with the command above and the CI workflow passes.
- Tests are added or updated where the change has any (the `SampleAppUITests` target covers the
  sample app).
- `CHANGELOG.md` has an entry for any user-visible change.
- README.md or the docs are updated if behaviour or setup changed.
- No App IDs, auth keys, REST keys or tokens are committed.
- The description says what changed, why, and how you tested it.

## Using an AI coding agent?

[AGENTS.md](AGENTS.md) has the commands and rules for this repository. Claude Code, Codex, Cursor,
GitHub Copilot and Gemini CLI read it.

## Code of Conduct

Please follow our [Code of Conduct](CODE_OF_CONDUCT.md) in all interactions with the project.

## License

By contributing you agree that your contributions are licensed under the repository's [LICENSE](LICENSE).

## Questions?

Open an issue, or see the [CometChat documentation](https://www.cometchat.com/docs).
