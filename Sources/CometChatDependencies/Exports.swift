// This target attaches the Chat SDK and Cards dependencies to the binary products.
// Binary targets cannot declare package dependencies themselves.
// All three products share the dependencies carried by this wrapper target.
import CometChatSDK
import CometChatCardsSwift
