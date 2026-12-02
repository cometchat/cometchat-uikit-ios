import Foundation

/// Whether a call can be made, and whether one can be shown — Android's
/// `CallsUtils` gate (`chatuikit-core/.../utils/CallsUtils.kt` on dev-v6), plus the
/// seam for deviation 1.
///
/// The Kit's `enableCalling` setting is `CometChatSession.initialize(…enableCalling:)`,
/// off by default as on Android (`CometChatUIKit.kt:203`).
@MainActor
public enum CallingAvailability {

    /// The Calls SDK is linked. Android's `Class.forName` check (`:39-55`), cached
    /// after the first look as Android caches it; v5 makes the same check
    /// (`CallingDefaultBuilder.swift:16`).
    public static var isCallsSDKPresent: Bool {
        if let cached = cachedSDKPresent { return cached }
        let present = NSClassFromString("CometChatCallsSDK.CometChatCalls") != nil
        cachedSDKPresent = present
        return present
    }

    /// The Calls SDK is present **and** the Kit's `enableCalling` setting is on —
    /// Android's `isCallingEnabled` (`:70-86`).
    public static var isCallingEnabled: Bool {
        isCallsSDKPresent && enableCalling
    }

    /// Deviation 1 (plan D6): a call screen exists to open — the Kit was compiled with
    /// the Calls SDK, so its call screens are built in, **and** calling is on
    /// (plans/ios-uikit-v6-calls/CometChatCore.md §5). A build without the Calls SDK
    /// keeps the buttons for a host that handles the tap itself, as before.
    ///
    /// Computed, not set at login: a header built before `initialize` finishes reads the
    /// same answer as one built after.
    public static var isCallScreenAvailable: Bool {
        callScreenAvailable ?? (CallsSDKLinkage.isCompiledIn && isCallingEnabled)
    }

    // Set by `CometChatSession.initialize(…enableCalling:)`.
    static var enableCalling = false
    /// Tests only: forces `isCallScreenAvailable`; `nil` computes it.
    static var callScreenAvailable: Bool?
    static var cachedSDKPresent: Bool?
}
