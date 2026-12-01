//
//  CometChatAttachmentTray.swift
//  CometChatUIKitSwift
//
//  Horizontal strip of attachment preview tiles shown above the composer input while
//  the user is staging a multi-attachment message. Image/video render as 72×72
//  thumbnails; files/audio render as 200×72 chips (per the design system).
//

import UIKit

/// Flow layout whose single row runs right to left, used while the tray is in a
/// right-to-left layout direction.
///
/// UIKit's flow layout mirrors a horizontal row only while its content fits: once the tiles
/// are wider than the tray it keeps them left to right, so the first tile sat at the far
/// left and the tray opened scrolled to its right end, showing the last tiles first
/// (ENG-57120). `flipsHorizontallyInOppositeLayoutDirection` doesn't help, because the
/// kit's forced direction doesn't reach the flip. So this layout places the frames itself,
/// from the right (start) edge. The tray uses a plain flow layout in left to right.
private final class CometChatAttachmentTrayRTLFlowLayout: UICollectionViewFlowLayout {

    private var attributes: [UICollectionViewLayoutAttributes] = []
    private var contentWidth: CGFloat = 0

    /// Width available to the tiles, inside the scroll view's insets.
    private var availableWidth: CGFloat {
        guard let collectionView else { return 0 }
        let inset = collectionView.adjustedContentInset
        return collectionView.bounds.width - inset.left - inset.right
    }

    override func prepare() {
        super.prepare()
        attributes = []
        guard let collectionView else { return }

        let delegate = collectionView.delegate as? UICollectionViewDelegateFlowLayout
        let count = collectionView.numberOfItems(inSection: 0)
        let sizes: [CGSize] = (0..<count).map { item in
            let path = IndexPath(item: item, section: 0)
            return delegate?.collectionView?(collectionView, layout: self, sizeForItemAt: path) ?? itemSize
        }
        let tilesWidth = sizes.reduce(0) { $0 + $1.width } + CGFloat(max(count - 1, 0)) * minimumLineSpacing
        // A short row still fills the tray, so it stays against the right (start) edge.
        contentWidth = max(sectionInset.left + tilesWidth + sectionInset.right, availableWidth)

        var trailingX = contentWidth - sectionInset.right
        for (item, size) in sizes.enumerated() {
            let itemAttributes = UICollectionViewLayoutAttributes(forCellWith: IndexPath(item: item, section: 0))
            itemAttributes.frame = CGRect(x: trailingX - size.width, y: sectionInset.top,
                                          width: size.width, height: size.height)
            attributes.append(itemAttributes)
            trailingX -= size.width + minimumLineSpacing
        }
    }

    override var collectionViewContentSize: CGSize {
        CGSize(width: contentWidth, height: super.collectionViewContentSize.height)
    }

    override func layoutAttributesForElements(in rect: CGRect) -> [UICollectionViewLayoutAttributes]? {
        attributes.filter { $0.frame.intersects(rect) }
    }

    override func layoutAttributesForItem(at indexPath: IndexPath) -> UICollectionViewLayoutAttributes? {
        attributes.indices.contains(indexPath.item) ? attributes[indexPath.item] : nil
    }
}

public final class CometChatAttachmentTray: UIView {

    /// Layout direction state (ENG-41328): a base component, so it never has its own setting.
    let kitDirection = CometChatLayoutDirectionState()

    /// Applies the component's (or the global) direction to this view and its subviews.
    public override func layoutSubviews() {
        kitApplyLayoutDirection()
        super.layoutSubviews()
        updateLayoutForDirection()
    }


    /// Tapped the remove/cancel control on a tile.
    public var onRemove: ((AttachmentTile) -> Void)?
    /// Tapped retry on a failed tile.
    public var onRetry: ((AttachmentTile) -> Void)?
    /// Tapped the tile body (not a control) — used to open the media viewer.
    public var onTileTapped: ((AttachmentTile) -> Void)?

    private var tiles: [AttachmentTile] = []

    private let rowHeight: CGFloat = 72

    private static func makeLayout(rightToLeft: Bool) -> UICollectionViewFlowLayout {
        let layout: UICollectionViewFlowLayout = rightToLeft ? CometChatAttachmentTrayRTLFlowLayout() : UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = 8
        layout.minimumInteritemSpacing = 8
        layout.sectionInset = UIEdgeInsets(top: 0, left: CometChatSpacing.Padding.p3,
                                           bottom: 0, right: CometChatSpacing.Padding.p3)
        return layout
    }

    private lazy var collectionView: UICollectionView = {
        let collection = UICollectionView(frame: .zero, collectionViewLayout: Self.makeLayout(rightToLeft: false))
        collection.translatesAutoresizingMaskIntoConstraints = false
        collection.backgroundColor = .clear
        collection.showsHorizontalScrollIndicator = false
        collection.alwaysBounceHorizontal = true
        collection.clipsToBounds = false
        collection.register(CometChatAttachmentTileCell.self, forCellWithReuseIdentifier: CometChatAttachmentTileCell.reuseId)
        collection.dataSource = self
        collection.delegate = self
        return collection
    }()

    public override init(frame: CGRect) {
        super.init(frame: frame)
        buildUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func buildUI() {
        backgroundColor = .clear
        clipsToBounds = false
        addSubview(collectionView)
        NSLayoutConstraint.activate([
            // Top padding leaves room for the badge that overhangs the tile corner.
            collectionView.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            collectionView.leadingAnchor.constraint(equalTo: leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
            collectionView.heightAnchor.constraint(equalToConstant: rowHeight)
        ])
    }

    /// Switches the collection view between the plain flow layout and the right-to-left one
    /// when the tray's direction changes, and opens the tray on its first tile: the right end
    /// in right to left (ENG-57120), the left end otherwise.
    private func updateLayoutForDirection() {
        let rightToLeft = collectionView.effectiveUserInterfaceLayoutDirection == .rightToLeft
        guard rightToLeft != (collectionView.collectionViewLayout is CometChatAttachmentTrayRTLFlowLayout) else { return }
        collectionView.setCollectionViewLayout(Self.makeLayout(rightToLeft: rightToLeft), animated: false)
        collectionView.layoutIfNeeded()
        let inset = collectionView.adjustedContentInset
        let startX = rightToLeft
            ? collectionView.contentSize.width - collectionView.bounds.width + inset.right
            : -inset.left
        collectionView.contentOffset.x = max(startX, -inset.left)
    }

    /// Replace the tray contents and reload.
    public func set(tiles: [AttachmentTile]) {
        self.tiles = tiles
        collectionView.reloadData()
    }

    /// Update a single tile in place (e.g. on progress) without a full reload.
    public func update(tile: AttachmentTile) {
        guard let index = tiles.firstIndex(where: { $0.fileId == tile.fileId }) else { return }
        let indexPath = IndexPath(item: index, section: 0)
        if let cell = collectionView.cellForItem(at: indexPath) as? CometChatAttachmentTileCell {
            configure(cell, with: tiles[index])
        }
    }

    private func configure(_ cell: CometChatAttachmentTileCell, with tile: AttachmentTile) {
        cell.configure(with: tile)
        cell.onClose = { [weak self] in self?.onRemove?(tile) }
        cell.onRetry = { [weak self] in self?.onRetry?(tile) }
        cell.onTileTap = { [weak self] in self?.onTileTapped?(tile) }
    }
}

extension CometChatAttachmentTray: UICollectionViewDataSource {

    public func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return tiles.count
    }

    public func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: CometChatAttachmentTileCell.reuseId, for: indexPath)
        if let tileCell = cell as? CometChatAttachmentTileCell {
            configure(tileCell, with: tiles[indexPath.item])
        }
        return cell
    }
}

extension CometChatAttachmentTray: UICollectionViewDelegateFlowLayout {

    // Tile taps are routed through the cell (`onTileTap`) so the ✕ badge and the tile
    // body stay distinct; we don't use collection-view selection here.

    public func collectionView(_ collectionView: UICollectionView,
                               layout collectionViewLayout: UICollectionViewLayout,
                               sizeForItemAt indexPath: IndexPath) -> CGSize {
        let kind = tiles[indexPath.item].kind
        switch kind {
        case .image, .video:
            return CometChatAttachmentTileCell.mediaSize
        case .audio, .file:
            return CometChatAttachmentTileCell.chipSize
        }
    }
}
