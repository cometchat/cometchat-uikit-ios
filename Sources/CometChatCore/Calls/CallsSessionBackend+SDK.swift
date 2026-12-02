#if canImport(CometChatCallsSDK)
import Foundation
import CometChatCallsSDK

/// The real Calls SDK behind `CallsSession` — one of the few files that import it
/// (plans/ios-uikit-v6-calls/CometChatCore.md §6). Kept to the SDK calls themselves so the
/// orchestration stays testable without a network.
extension CallsSessionBackend {

    static let sdk = CallsSessionBackend(
        isAvailable: true,
        initialize: { appID, region, hosts in
            // The three hosts apart, not `set(host:)`: that one overrides every base, and the
            // calls API (`call_tokens`) then goes to the chat API (`HostOverride.callsHost`).
            // nil keeps the SDK's defaults.
            let settings = CallAppSettingsBuilder().set(appID: appID).set(region: region)
                .set(adminHost: hosts?.admin).set(clientHost: hosts?.client).set(callsHost: hosts?.calls)
                .build()
            return await awaitCallback(timeout: .seconds(15), fallback: .failure(.callsTimeout("init"))) { resume in
                CometChatCalls(callsAppSettings: settings, onSuccess: { _ in
                    resume(.success(()))
                }, onError: { error in
                    resume(.failure(CometChatError(callsException: error)))
                })
            }
        },
        isLoggedIn: { CometChatCalls.getLoggedInUser() != nil },
        login: { authToken in
            await awaitCallback(timeout: .seconds(15), fallback: .failure(.callsTimeout("login"))) { resume in
                CometChatCalls.login(authToken: authToken, onSuccess: { _ in
                    resume(.success(()))
                }, onError: { error in
                    resume(.failure(CometChatError(callsException: error)))
                })
            }
        },
        logout: {
            // With no stored token the SDK calls neither callback, so do not ask.
            guard CometChatCalls.getUserAuthToken() != nil else { return }
            await awaitCallback(timeout: .seconds(10), fallback: ()) { resume in
                CometChatCalls.logout(onSuccess: { _ in resume(()) }, onError: { _ in resume(()) })
            }
        })
}

extension CometChatError {
    init(callsException error: CometChatCallException?) {
        self.init(code: error?.errorCode ?? "CALLS_ERROR",
                  message: error?.errorDescription ?? "The Calls SDK reported an error")
    }
}
#endif
