import SwiftUI
import WebKit

/// Contenido de la ventana "Novedades": el changelog renderizado con el mismo CSS que la vista
/// previa de Markdown, sin JavaScript (el texto viene del bundle, pero no hace falta).
struct WhatsNewView: View {
    @ObservedObject var model: WhatsNewModel
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            WhatsNewWebView(html: renderMarkdownDocument(model.notes, title: L("Novedades de GNote++"),
                                                         theme: colorScheme == .dark ? .dark : .light))
            Divider()
            HStack {
                Spacer()
                // Escape o Enter cierran: la ventana se abre sola y no debe costar quitarla.
                Button(L("Cerrar")) { NSApp.keyWindow?.performClose(nil) }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(12)
        }
        .frame(minWidth: 460, idealWidth: 560, minHeight: 360, idealHeight: 560)
        .background {
            // Escape: botón invisible con .cancelAction (el visible ya usa .defaultAction).
            Button("") { NSApp.keyWindow?.performClose(nil) }
                .keyboardShortcut(.cancelAction)
                .opacity(0)
        }
        // SwiftUI puede restaurar la ventana al relanzar sin pasar por el menú ni el arranque.
        .onAppear { if model.notes.isEmpty { model.showCurrentVersion() } }
    }
}

private struct WhatsNewWebView: NSViewRepresentable {
    let html: String

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        guard context.coordinator.loadedHTML != html else { return }
        context.coordinator.loadedHTML = html
        webView.loadHTMLString(html, baseURL: nil)
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var loadedHTML: String?

        /// Un enlace del changelog se abre en el navegador, no dentro de la ventana.
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
            if navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url {
                if url.scheme == "https" || url.scheme == "http" { NSWorkspace.shared.open(url) }
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
    }
}
