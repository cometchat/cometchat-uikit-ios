import UIKit
import CometChatSDK
import CometChatCore

// The table — v5's six data-source / delegate methods and the trailing swipe, kept `open`
// (V5SM `:286-379`). v6's `CometChatListBase` is not the table's data source, so these conform
// here rather than override.

extension CometChatSavedMessages: UITableViewDataSource, UITableViewDelegate {

    /// One flat section (tests.md #30).
    open func numberOfSections(in tableView: UITableView) -> Int { 1 }

    open func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        rows.count
    }

    open func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        UITableView.automaticDimension
    }

    open func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: CometChatSavedMessageListItem.reuseIdentifier,
                                                 for: indexPath)
        guard indexPath.row < rows.count else { return cell }
        let item = rows[indexPath.row]
        (cell as? CometChatSavedMessageListItem)?.configure(
            with: item, style: style, dateText: dateText(for: item), textFormatters: resolvedTextFormatters)
        cell.accessibilityIdentifier = "cometchat.savedMessages.row.\(item.id)"
        return cell
    }

    /// v5's (V5SM `:357`): deselect, then the SDK message behind the row; past the end, nothing.
    open func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.row < rows.count,
              let message = viewModel.sdkMessage(for: rows[indexPath.row].id) else { return }
        onMessageClicked?(message)
    }

    /// v5's swipe, exactly (V5SM `:363-379`) — the **only** unsave trigger (SM-D4, §6.1 A13):
    /// one destructive "Unsave" in the style's colour with the `bookmark-add` glyph; its handler
    /// calls `completion(false)` so the row stays until confirmed, then asks the store for the
    /// confirmation. None with `hideUnsaveOption`. No long-press menu is implemented
    /// (`contextMenuConfigurationForRowAt` is the table's default, `nil` — U6 not copied).
    open func tableView(_ tableView: UITableView,
                        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard !hideUnsaveOption, indexPath.row < rows.count else { return nil }
        let item = rows[indexPath.row]
        let action = UIContextualAction(style: .destructive, title: CometChatStrings.optionUnsave) {
            [weak self] _, _, completion in
            completion(false)
            self?.viewModel.requestUnsave(item)
        }
        action.backgroundColor = style.unsaveActionBackgroundColor ?? theme.error
        action.image = CometChatAsset.bookmarkAdd.uiImage.withRenderingMode(.alwaysTemplate)
        action.accessibilityLabel = CometChatStrings.optionUnsave
        return UISwipeActionsConfiguration(actions: [action])
    }
}
