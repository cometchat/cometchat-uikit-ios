//
//  CometChatEmojiKeyboard.swift
 
//
//  Created by Abdullah Ansari on 08/06/22.
//

import UIKit
import CometChatSDK

protocol CometChatEmojiKeyboardPresentable {
   var string: String { get }
   var rowVC: UIViewController & PanModalPresentable { get }
}


public class CometChatEmojiKeyboard: UIViewController, PanModalPresentable {
    /// Layout direction state (ENG-41328); the global is captured when the object is created.
    let kitDirection = CometChatLayoutDirectionState()

    // MARK: - Properties
    var cancel: UIButton!
    var header: UILabel!
    var emojiCollectionView: UICollectionView!
    var emojiSetCollectionView: UICollectionView!
    var headerView: UIView!
    var onClick: ((_ emoji: CometChatEmoji) -> Void)?
    var hideSearch: Bool?
    public static var style: EmojiKeyboardStyle = EmojiKeyboardStyle()
    public var style: EmojiKeyboardStyle = CometChatEmojiKeyboard.style
    var selectedEmojiSetCategoryIndex: Int = 0
    var onCancel: (() -> ())?
    
    var panScrollable: UIScrollView?
    var shortFormHeight: PanModalHeight {
        return .contentHeight(CGFloat(400.0))
    }
    var emojiCategories: [CometChatEmojiCategory] = []
    
    // MARK: - Lifecycle
    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        kitApplyLayoutDirection()
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupCollectionView()
        fetchEmojis()
    }
    
    private func setupUI() {
        view.backgroundColor = style.background
        
        // Header View
        headerView = UIView()
        headerView.translatesAutoresizingMaskIntoConstraints = false
        headerView.backgroundColor = style.background
        view.addSubview(headerView)
        
        // Header Label
        header = UILabel()
        header.translatesAutoresizingMaskIntoConstraints = false
        header.text = "EMOJI_KEYBOARD".localize()
        header.textColor = style.titleColor
        header.font = style.titleFont
        header.adjustsFontForContentSizeCategory = true
        header.textAlignment = .center
        headerView.addSubview(header)
        
        // Cancel Button
        cancel = UIButton(type: .system)
        cancel.translatesAutoresizingMaskIntoConstraints = false
        cancel.setTitle("CANCEL".localize(), for: .normal)
        cancel.setTitleColor(style.cancelButtonTint, for: .normal)
        cancel.addTarget(self, action: #selector(onCancelClick(_:)), for: .touchUpInside)
        headerView.addSubview(cancel)
        
        // Emoji Collection View
        let emojiLayout = UICollectionViewFlowLayout()
        emojiLayout.scrollDirection = .vertical
        emojiCollectionView = UICollectionView(frame: .zero, collectionViewLayout: emojiLayout)
        emojiCollectionView.translatesAutoresizingMaskIntoConstraints = false
        emojiCollectionView.backgroundColor = style.background
        view.addSubview(emojiCollectionView)
        
        // Emoji Set Collection View
        let emojiSetLayout = UICollectionViewFlowLayout()
        emojiSetLayout.scrollDirection = .horizontal
        emojiSetCollectionView = UICollectionView(frame: .zero, collectionViewLayout: emojiSetLayout)
        emojiSetCollectionView.translatesAutoresizingMaskIntoConstraints = false
        emojiSetCollectionView.backgroundColor = style.background
        view.addSubview(emojiSetCollectionView)
        
        // Constraints
        NSLayoutConstraint.activate([
            
            // Emoji Collection View Constraints
            emojiCollectionView.topAnchor.constraint(equalTo: emojiSetCollectionView.bottomAnchor),
            emojiCollectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            emojiCollectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            emojiCollectionView.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.8),
            
            // Emoji Set Collection View Constraints
            emojiSetCollectionView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            emojiSetCollectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            emojiSetCollectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            emojiSetCollectionView.heightAnchor.constraint(equalToConstant: 50)
        ])
    }
    
    private func setupCollectionView() {
        // Emoji Collection View Setup
        emojiCollectionView.delegate = self
        emojiCollectionView.dataSource = self
        let headerNib = UINib(nibName: "CometChatEmojiHeader", bundle: CometChatUIKit.bundle)
        emojiCollectionView.register(headerNib, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: CometChatEmojiHeader.identifier)
        let emojiNib = UINib(nibName: "CometChatEmojiKeyboardItem", bundle: CometChatUIKit.bundle)
        emojiCollectionView.register(emojiNib, forCellWithReuseIdentifier: CometChatEmojiKeyboardItem.idetifier)
        
        // Emoji Set Collection View Setup
        emojiSetCollectionView.delegate = self
        emojiSetCollectionView.dataSource = self
        emojiSetCollectionView.register(emojiNib, forCellWithReuseIdentifier: CometChatEmojiKeyboardItem.idetifier)
    }
    
    private func fetchEmojis() {
        CometChatEmojiCategoryJSON.getEmojis { [weak self] data in
            guard let strongSelf = self else { return }
            do {
                strongSelf.emojiCategories = try JSONDecoder().decode(CometChatEmojiCategories.self, from: data).emojiCategory
                DispatchQueue.main.async {
                    strongSelf.emojiCollectionView.reloadData()
                    strongSelf.emojiSetCollectionView.reloadData()
                }
            } catch let error {
                CometChatLogger.error("\(error.localizedDescription)")
            }
        }
    }
    
    @objc private func onCancelClick(_ sender: UIButton) {
        if let onCancel = onCancel {
            onCancel()
        }
    }
    
    // MARK: - Chainable Methods
    @discardableResult
    public func setOnClick(onClick: @escaping ((_ emoji: CometChatEmoji) -> Void)) -> Self {
        self.onClick = onClick
        return self
    }
    
    @discardableResult
    public func set(onCancel: @escaping (() -> ())) -> Self {
        self.onCancel = onCancel
        return self
    }
}

extension CometChatEmojiKeyboard: UICollectionViewDelegate, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    
    public func numberOfSections(in collectionView: UICollectionView) -> Int {
        if collectionView == emojiCollectionView {
            return emojiCategories.count
        }
        return 1
    }
    
    public func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        if collectionView == emojiCollectionView {
            return emojiCategories[section].emojis.count
        }
        return emojiCategories.count
    }
    
    public func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        if collectionView == emojiCollectionView {
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: CometChatEmojiKeyboardItem.idetifier, for: indexPath) as! CometChatEmojiKeyboardItem
            cell.emojiIcon.image = emojiCategories[indexPath.section].emojis[indexPath.row].emoji.textToImage()
            return cell
        }
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: CometChatEmojiKeyboardItem.idetifier, for: indexPath) as! CometChatEmojiKeyboardItem
        
        cell.emojiIcon.image =   UIImage(named: emojiCategories[indexPath.row].symbol, in: CometChatUIKit.bundle, compatibleWith: nil)
        
        if indexPath.row == selectedEmojiSetCategoryIndex {
            cell.emojiIcon.tintColor = style.selectedCategoryIconTint
        } else {
            cell.emojiIcon.tintColor = style.categoryIconTint
        }
        
        return cell
    }
    
    public func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        if collectionView == emojiCollectionView {
            onClick?(emojiCategories[indexPath.section].emojis[indexPath.row])
        } else if collectionView == emojiSetCollectionView {
            let index = IndexPath(row: emojiCategories.count - 1, section: indexPath.row)
            emojiCollectionView.scrollToItem(at: index, at: .centeredVertically, animated: true)
            self.selectedEmojiSetCategoryIndex = indexPath.row
            self.emojiSetCollectionView.reloadData()
        }
        
    }
    
    public func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        if collectionView == emojiCollectionView {
            return CGSize(width: 30, height: 30)
        }
        return CGSize(width: UIScreen.main.bounds.width / 8 * 0.75, height: 24)
    }
    
    public func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, insetForSectionAt section: Int) -> UIEdgeInsets {
        if collectionView == emojiCollectionView {
            return UIEdgeInsets(top: 5, left: 15, bottom: 5, right: 15)
        }
        return UIEdgeInsets(top: 0, left: 15, bottom: 0, right: 15)
    }
    
    public func collectionView(_ collectionView: UICollectionView, viewForSupplementaryElementOfKind kind: String, at indexPath: IndexPath) -> UICollectionReusableView {
        if collectionView == emojiCollectionView {
            switch kind {
            case UICollectionView.elementKindSectionHeader:
                let headerView = collectionView.dequeueReusableSupplementaryView(ofKind: kind, withReuseIdentifier: CometChatEmojiHeader.identifier, for: indexPath) as! CometChatEmojiHeader
                headerView.category.text = emojiCategories[indexPath.section].localizedName
                headerView.category.textColor = style.sectionHeaderColor
                headerView.category.font = style.sectionHeaderFont
                return headerView
            default:
                CometChatLogger.debug("Either footer or default.")
            }
        }
        return UICollectionReusableView(frame: .zero)
    }
    
    public func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, referenceSizeForHeaderInSection section: Int) -> CGSize {
        if collectionView == emojiCollectionView {
            return CGSize(width: emojiCollectionView.frame.width, height: 30)
        }
        return CGSize()
    }
    
    public func collectionView(_ collectionView: UICollectionView, didEndDisplaying cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        if collectionView == emojiCollectionView {
            self.emojiSetCollectionView.scrollToItem(at: IndexPath(row: indexPath.section, section: 0), at: .centeredHorizontally, animated: true)
        }
    }
    
    open func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if scrollView == emojiCollectionView {
            let visibleIndexPaths = emojiCollectionView.indexPathsForVisibleItems
            let sortedIndexPaths = visibleIndexPaths.sorted { $0.item < $1.item }
            let topVisibleIndexPath = sortedIndexPaths.first
            if let topIndexPath = topVisibleIndexPath,
               let emojiSetCollectionViewCell = emojiSetCollectionView.cellForItem(at: IndexPath(row: topIndexPath.section, section: 0)) as? CometChatEmojiKeyboardItem {
                emojiSetCollectionViewCell.emojiIcon.tintColor = style.selectedCategoryIconTint
                self.selectedEmojiSetCategoryIndex =  topIndexPath.section
                self.emojiSetCollectionView.reloadData()
            }
        }
    }
    
    open func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {}
    
    open func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {}
    
    open func scrollViewWillBeginDecelerating(_ scrollView: UIScrollView) {}
    
    public func scrollViewWillEndDragging(_ scrollView: UIScrollView, withVelocity velocity: CGPoint, targetContentOffset: UnsafeMutablePointer<CGPoint>) {
    }
    
    
    public func collectionView(_ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
    }
}

extension CometChatEmojiKeyboard {
    
    @discardableResult
    public func hide(headerView: Bool) -> Self {
        self.headerView.isHidden = headerView
        return self
    }
    
}


// TODO: - This extension should be in separate file.
extension String {
    func textToImage() -> UIImage? {
        let nsString = (self as NSString)
        let font = UIFont.systemFont(ofSize: 30) // font.
        let stringAttributes = [NSAttributedString.Key.font: font]
        let imageSize = nsString.size(withAttributes: stringAttributes)
        
        // An empty string measures to .zero, and a zero-size image context aborts.
        guard imageSize.width > 0, imageSize.height > 0 else { return nil }
        
        // UIGraphicsImageRenderer owns its context, unlike the process-global
        // UIGraphicsBeginImageContextWithOptions stack.
        let renderer = UIGraphicsImageRenderer(size: imageSize)
        return renderer.image { _ in
            nsString.draw(at: CGPoint.zero, withAttributes: stringAttributes) // draw text within rect.
        }
    }
}
