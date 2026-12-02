import UIKit
import WebKit
import CometChatCore

/// The Kit's in-app web page — v5's `CometChatWebView` (`Shared/Helpers/CometChatWebView/CometChatWebView.swift`):
/// a `WKWebView` filling the safe area over the theme's background, the page's name as the title, no
/// large title. The message list opens a collaborative document or whiteboard in it
/// (`CometChatMessageList.openCollaborative(_:link:)`; android-bugs.md L308).
@MainActor
final class CometChatWebView: UIViewController {
    let url: URL
    private(set) lazy var webView = WKWebView()
    /// A close button on the left — set when the page is presented rather than pushed, where there
    /// is no back button.
    var showsCloseButton = false

    init(url: URL, title: String) {
        self.url = url
        super.init(nibName: nil, bundle: nil)
        self.title = title
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// The link a collaborative message carries, as the page loads it: trimmed (v5 trims a document's
    /// link), and only a web address — `nil` for an empty link or anything that is not http(s).
    static func url(_ link: String) -> URL? {
        let trimmed = link.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http" else { return nil }
        return url
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = CometChatUIKitTheme.shared.background1
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.accessibilityIdentifier = "cometchat.webview"
        view.addSubview(webView)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: safe.topAnchor),
            webView.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
        ])
        if showsCloseButton {
            navigationItem.leftBarButtonItem = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in
                self?.dismiss(animated: true)
            })
        }
        webView.load(URLRequest(url: url))
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.navigationBar.prefersLargeTitles = false
    }
}
