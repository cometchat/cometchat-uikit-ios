import Foundation

/// The sticker keyboard's data contract — Android's `StickerRepository`
/// (`chatuikit-core/…/domain/repository/StickerRepository.kt:12-20`). Implement it
/// to fetch stickers some other way, and hand it to ``GetStickersUseCase``.
public protocol StickerRepository: Sendable {
    /// Fetches every sticker set.
    func getStickers() async -> Result<[StickerSet], CometChatError>
}

/// The repository that delegates to a ``StickerDataSource`` — Android's
/// `StickerRepositoryImpl` (`chatuikit-core/…/data/repository/StickerRepositoryImpl.kt:13-25`).
public final class StickerRepositoryImpl: StickerRepository {

    private let dataSource: any StickerDataSource

    /// Creates a repository that fetches through `dataSource`.
    public init(dataSource: any StickerDataSource) {
        self.dataSource = dataSource
    }

    /// The data source's ``StickerDataSource/fetchStickers()`` result, unchanged.
    public func getStickers() async -> Result<[StickerSet], CometChatError> {
        await dataSource.fetchStickers()
    }
}

/// Fetches the sticker sets — Android's `GetStickersUseCase`
/// (`chatuikit-core/…/domain/usecase/GetStickersUseCase.kt:15-26`), `open` as there,
/// with an overridable call.
///
/// `@unchecked Sendable` because an `open` class cannot be checked: its one stored
/// property is an immutable `Sendable` reference. A subclass that adds mutable state
/// must keep it safe to call from any thread.
open class GetStickersUseCase: @unchecked Sendable {

    private let repository: any StickerRepository

    /// Creates a use case over `repository`.
    public init(repository: any StickerRepository) {
        self.repository = repository
    }

    /// Fetches every sticker set — Android's `operator fun invoke()`.
    open func callAsFunction() async -> Result<[StickerSet], CometChatError> {
        await repository.getStickers()
    }
}
