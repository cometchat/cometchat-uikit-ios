import SwiftUI
import UIKit

// The apps' bottom sheet: a half-height sheet that drags to full height on iPhone, and a form
// sheet on iPad — how the AI assistant chat history opens over an agent chat (Ashfaq's ruling;
// the history's plan D2). One definition per toolkit, so every app presents it the same way.

extension View {
    /// Presents `content` as the apps' bottom sheet while `isPresented` is true: medium and large
    /// detents with the grabber on iPhone; a form sheet on iPad, where detents do not apply.
    public func bottomSheet<Content: View>(isPresented: Binding<Bool>,
                                           @ViewBuilder content: @escaping () -> Content) -> some View {
        sheet(isPresented: isPresented) {
            content()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationSizing(.form)
        }
    }
}

extension UIViewController {
    /// Presents `viewController` as the apps' bottom sheet — the UIKit twin of
    /// ``SwiftUICore/View/bottomSheet(isPresented:content:)``: a form sheet, which is a
    /// medium / large sheet with the grabber on iPhone.
    public func presentBottomSheet(_ viewController: UIViewController, animated: Bool = true) {
        viewController.modalPresentationStyle = .formSheet
        if let sheet = viewController.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        present(viewController, animated: animated)
    }
}
