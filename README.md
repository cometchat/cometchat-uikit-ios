# CometChat iOS UI Kit v6

Release **6.0.0-beta.2**. Swift Package Manager only, prebuilt frameworks. iOS 18 and later.

This branch (`v6`) is published by the release pipeline of the private source repository. It is
regenerated on every release: open issues here, but do not open pull requests against it.

## Add the package

In Xcode: **File ▸ Add Package Dependencies…**, enter

```
https://github.com/cometchat/cometchat-uikit-ios.git
```

and set **Dependency Rule** to **Exact Version** `6.0.0-beta.2`. Or in `Package.swift`:

```swift
.package(url: "https://github.com/cometchat/cometchat-uikit-ios.git", exact: "6.0.0-beta.2")
```

| Product | Use it for |
|---|---|
| `CometChatSwiftUI` | SwiftUI components |
| `CometChatUIKit` | Native UIKit view controllers |
| `CometChatCore` | The model layer both toolkits share |

## Calling

For voice and video calling, add the
[`calls-sdk-ios`](https://github.com/cometchat/calls-sdk-ios) package (from 5.1.0) to your app.
See [Calling Integration](https://www.cometchat.com/docs/ui-kit/ios/v6/calling-integration#add-the-calls-sdk).

## Sample apps

`CometChatUIKit.xcworkspace` opens every sample, each in a SwiftUI and a UIKit flavour:

| Folder | What it shows |
|---|---|
| `Apps/SampleApp` | Chats, Calls, Users and Groups |
| `Apps/PushSampleApp` | The same app with APNs, VoIP push and CallKit |
| `Apps/AISampleApp` | AI agents |

Copy `Apps/Secrets.example.xcconfig` to `Apps/Secrets.xcconfig` (every sample reads that one file)
and fill in your App ID, Region and Auth Key from the [CometChat dashboard](https://app.cometchat.com/),
then pick your own team under **Signing & Capabilities**.

For push in `Apps/PushSampleApp` (APNs and VoIP), also set `CC_VOIP_PROVIDER_ID_PUSHSAMPLE_SWIFTUI` and `CC_VOIP_PROVIDER_ID_PUSHSAMPLE_UIKIT` in `Apps/Secrets.xcconfig` to your push provider id from the CometChat dashboard. Without them the push sample runs without push.

## Documentation

[cometchat.com/docs/ui-kit/ios](https://www.cometchat.com/docs/ui-kit/ios/overview)

## Licence

See [LICENSE.md](LICENSE.md) and [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
