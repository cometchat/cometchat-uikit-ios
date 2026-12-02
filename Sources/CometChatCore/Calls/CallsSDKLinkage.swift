import Foundation

#if canImport(CometChatCallsSDK)
import CometChatCallsSDK
#endif

/// Whether this build of the Kit was **compiled** with the Calls SDK
/// (plans/ios-uikit-v6-calls/plan.md D1).
///
/// Not the same question as `CallingAvailability.isCallsSDKPresent`, which asks the runtime
/// whether the SDK's class can be found. With the dependency declared in `Package.swift`
/// both are true; built with `COMETCHAT_UIKIT_NO_CALLS=1` both are false. If they ever
/// disagree, the Kit was compiled against one graph and launched in another.
enum CallsSDKLinkage {
    #if canImport(CometChatCallsSDK)
    static let isCompiledIn = true

    /// Names one SDK type so the module is linked, not merely found: a framework that is
    /// declared but never referenced can be dropped by the linker.
    static let sdkEntryPoint: String? = String(reflecting: CometChatCalls.self)
    #else
    static let isCompiledIn = false
    static let sdkEntryPoint: String? = nil
    #endif
}
