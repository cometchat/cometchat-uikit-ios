import SwiftUI
import UIKit
import CometChatCore

// What the iPad split view's detail column shows before a chat is picked — v5's master app's
// `ConversationsWelcomeViewController` (`SplitScreenViewController.swift:86-140`, 0ae93423b): a
// 60-pt chat-bubbles symbol, "Welcome to your Conversations" in bold 20 and a line in 14 under it,
// centred, 40 from each side, the symbol's centre 60 above the middle. Both toolkits' apps show it,
// so it is drawn twice here, once per toolkit, from the same numbers.

/// v5's numbers, shared by the two drawings.
enum SplitWelcomeMetrics {
    static let symbol = "bubble.left.and.bubble.right.fill"
    static let symbolSize: CGFloat = 60
    static let symbolOffset: CGFloat = -60
    static let titleSize: CGFloat = 20
    static let subtitleSize: CGFloat = 14
    static let symbolToTitle: CGFloat = 24
    static let titleToSubtitle: CGFloat = 8
    static let sideInset: CGFloat = 40
}

/// A Core palette token as a colour that follows light and dark — v5's `CometChatTheme` reads.
func splitWelcomeColor(_ token: CometChatPalette.Token) -> UIColor {
    UIColor { traits in
        let c = CometChatPalette.color(token, traits.userInterfaceStyle == .dark ? .dark : .light)
        return UIColor(red: c.red, green: c.green, blue: c.blue, alpha: c.alpha)
    }
}

/// The SwiftUI apps' welcome screen (``AppSplitView``'s detail with nothing selected).
public struct ConversationsWelcomeView: View {
    public init() {}

    public var body: some View {
        // v5 pins the symbol's centre 60 above the middle and hangs the text from it: the column
        // and the full-size backdrop meet on that one guide.
        ZStack(alignment: Alignment(horizontal: .center, vertical: .splitWelcomeSymbol)) {
            Color(uiColor: splitWelcomeColor(.background1))
                .ignoresSafeArea()
                .alignmentGuide(.splitWelcomeSymbol) { $0[VerticalAlignment.center] + SplitWelcomeMetrics.symbolOffset }
            VStack(spacing: 0) {
                Image(systemName: SplitWelcomeMetrics.symbol)
                    .font(.system(size: SplitWelcomeMetrics.symbolSize, weight: .regular))
                    .foregroundStyle(Color(uiColor: splitWelcomeColor(.textSecondary)))
                    .alignmentGuide(.splitWelcomeSymbol) { $0[VerticalAlignment.center] }
                    .accessibilityHidden(true)
                Text(AppSupportStrings.welcomeTitle)
                    .font(.system(size: SplitWelcomeMetrics.titleSize, weight: .bold))
                    .foregroundStyle(Color(uiColor: splitWelcomeColor(.textPrimary)))
                    .padding(.top, SplitWelcomeMetrics.symbolToTitle)
                Text(AppSupportStrings.welcomeSubtitle)
                    .font(.system(size: SplitWelcomeMetrics.subtitleSize))
                    .foregroundStyle(Color(uiColor: splitWelcomeColor(.textSecondary)))
                    .padding(.top, SplitWelcomeMetrics.titleToSubtitle)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, SplitWelcomeMetrics.sideInset)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("app.split.welcome")
        }
    }
}

extension VerticalAlignment {
    /// The welcome screen's symbol centre.
    private enum SplitWelcomeSymbol: AlignmentID {
        static func defaultValue(in d: ViewDimensions) -> CGFloat { d[VerticalAlignment.center] }
    }

    static let splitWelcomeSymbol = VerticalAlignment(SplitWelcomeSymbol.self)
}

/// The UIKit apps' welcome screen (``AppSplitViewController``'s secondary with nothing shown).
public final class ConversationsWelcomeViewController: UIViewController {

    let iconImageView: UIImageView = {
        let imageView = UIImageView()
        let config = UIImage.SymbolConfiguration(pointSize: SplitWelcomeMetrics.symbolSize, weight: .regular)
        imageView.image = UIImage(systemName: SplitWelcomeMetrics.symbol, withConfiguration: config)
        imageView.tintColor = splitWelcomeColor(.textSecondary)
        imageView.translatesAutoresizingMaskIntoConstraints = false
        return imageView
    }()

    let titleLabel: UILabel = {
        let label = UILabel()
        label.text = AppSupportStrings.welcomeTitle
        label.font = .boldSystemFont(ofSize: SplitWelcomeMetrics.titleSize)
        label.textColor = splitWelcomeColor(.textPrimary)
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    let subtitleLabel: UILabel = {
        let label = UILabel()
        label.text = AppSupportStrings.welcomeSubtitle
        label.font = .systemFont(ofSize: SplitWelcomeMetrics.subtitleSize)
        label.textColor = splitWelcomeColor(.textSecondary)
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = splitWelcomeColor(.background1)
        // On the title, which is an accessibility element; the plain view is not one.
        titleLabel.accessibilityIdentifier = "app.split.welcome"
        [iconImageView, titleLabel, subtitleLabel].forEach(view.addSubview)
        let inset = SplitWelcomeMetrics.sideInset
        // v5 pinned to the view's edges; on iOS 26 the detail column runs under the floating sidebar
        // and "beside" is its safe area, so the column is the safe area's.
        let area = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            iconImageView.centerXAnchor.constraint(equalTo: area.centerXAnchor),
            iconImageView.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: SplitWelcomeMetrics.symbolOffset),
            titleLabel.topAnchor.constraint(equalTo: iconImageView.bottomAnchor, constant: SplitWelcomeMetrics.symbolToTitle),
            titleLabel.leadingAnchor.constraint(equalTo: area.leadingAnchor, constant: inset),
            titleLabel.trailingAnchor.constraint(equalTo: area.trailingAnchor, constant: -inset),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: SplitWelcomeMetrics.titleToSubtitle),
            subtitleLabel.leadingAnchor.constraint(equalTo: area.leadingAnchor, constant: inset),
            subtitleLabel.trailingAnchor.constraint(equalTo: area.trailingAnchor, constant: -inset),
        ])
    }
}
