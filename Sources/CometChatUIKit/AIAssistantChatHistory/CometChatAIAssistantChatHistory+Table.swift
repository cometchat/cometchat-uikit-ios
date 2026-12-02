import UIKit
import CometChatSDK
import CometChatCore

// The table — v5's data source and delegate (V5 `:452-560`), kept `open`: one section per day,
// v5's date header, the trailing swipe and the long-press menu from one option list, the
// View toolkit's page trigger.

extension CometChatAIAssistantChatHistory: UITableViewDataSource, UITableViewDelegate {

    open func numberOfSections(in tableView: UITableView) -> Int { sections.count }

    open func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sections.indices.contains(section) ? sections[section].entries.count : 0
    }

    open func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: CometChatAIAssistantChatHistoryListItem.reuseIdentifier,
                                                 for: indexPath)
        if let entry = entry(at: indexPath) {
            (cell as? CometChatAIAssistantChatHistoryListItem)?.configure(with: entry, style: style, theme: theme)
            cell.accessibilityIdentifier = "cometchat.aiAssistantChatHistory.row.\(entry.id)"
        }
        return cell
    }

    /// v5's header (V5 `:462-502`); none with `hideDateSeparator`.
    open func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        guard !hideDateSeparator, sections.indices.contains(section),
              let header = tableView.dequeueReusableHeaderFooterView(
                withIdentifier: AIAssistantChatHistoryDateHeaderView.reuseIdentifier) as? AIAssistantChatHistoryDateHeaderView
        else { return nil }
        header.configure(text: headerText(for: sections[section]), style: style, theme: theme,
                         pageColor: style.backgroundColor ?? theme.background1)
        return header
    }

    open func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        hideDateSeparator ? 0 : UITableView.automaticDimension
    }

    /// A row was tapped: v5's closure and the delegate, with the SDK message behind it.
    open func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let message = message(at: indexPath) else { return }
        onMessageClicked?(message)
        delegate?.onItemClick?(message: message, indexPath: indexPath)
    }

    /// v5's trailing swipe (V5 `:524-542`), over the one option list; no full swipe. Each handler
    /// calls `completion(false)` so the row stays until the delete is confirmed.
    open func tableView(_ tableView: UITableView,
                        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard let message = message(at: indexPath) else { return nil }
        let options = configureOptions(for: message)
        guard !options.isEmpty else { return nil }
        let actions = options.map { option in
            let action = UIContextualAction(style: option.isDestructive ? .destructive : .normal,
                                            title: option.title) { [weak self] _, _, completion in
                completion(false)
                self?.perform(option, message: message, indexPath: indexPath)
            }
            action.backgroundColor = option.backgroundColor ?? (option.isDestructive ? theme.error : theme.neutral500)
            action.image = option.icon?.withTintColor(option.titleColor ?? theme.textWhite, renderingMode: .alwaysOriginal)
            action.accessibilityLabel = option.title
            return action
        }
        let configuration = UISwipeActionsConfiguration(actions: actions)
        configuration.performsFirstActionWithFullSwipe = false
        return configuration
    }

    /// The long-press menu (Android's popup) over the same list.
    open func tableView(_ tableView: UITableView, contextMenuConfigurationForRowAt indexPath: IndexPath,
                        point: CGPoint) -> UIContextMenuConfiguration? {
        guard let message = message(at: indexPath),
              let menu = configureMenu(for: message, indexPath: indexPath) else { return nil }
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in menu }
    }

    open func scrollViewDidScroll(_ scrollView: UIScrollView) {
        pageIfNearEnd()
    }
}
