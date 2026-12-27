import UIKit
import WebKit

/// Shows the bundled index.html and supplies the native features it needs.
final class TrackerViewController: UIViewController {
    private let store: TrackerStore
    private(set) var webView: WKWebView!
    private var saveFailureShown = false

    init(store: TrackerStore = TrackerStore()) {
        self.store = store
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        let green = UIColor(red: 0, green: 0x4B / 255, blue: 0x23 / 255, alpha: 1)
        let page = UIColor(red: 0xF8 / 255, green: 0xF5 / 255, blue: 0xEF / 255, alpha: 1)
        view.backgroundColor = page

        let configuration = WKWebViewConfiguration()
        configuration.userContentController.add(WeakMessageHandler(self), name: "app")
        // iPad defaults to desktop mode, which ignores the real width in Split View.
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile
        webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.isOpaque = false
        webView.backgroundColor = page
        webView.scrollView.keyboardDismissMode = .interactive

        let statusBarBackdrop = UIView()
        statusBarBackdrop.backgroundColor = green

        for subview in [statusBarBackdrop, webView!] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            statusBarBackdrop.topAnchor.constraint(equalTo: view.topAnchor),
            statusBarBackdrop.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            statusBarBackdrop.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            statusBarBackdrop.bottomAnchor.constraint(equalTo: safe.topAnchor),
            webView.topAnchor.constraint(equalTo: safe.topAnchor),
            webView.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if webView.url == nil { loadTracker() }
    }

    /// Always re-reads the saved file, so a reload never brings back old data.
    private func loadTracker() {
        do {
            let saved = try store.load()
            let literal = String(decoding: try JSONEncoder().encode(saved), as: UTF8.self)
            let bridge = try String(contentsOf: Self.resource("Bridge", "js"), encoding: .utf8)
            let controller = webView.configuration.userContentController
            controller.removeAllUserScripts()
            controller.addUserScript(WKUserScript(
                source: "(function () { 'use strict';\nconst SAVED = \(literal);\n\(bridge)\n})();",
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
            let page = Self.resource("index", "html")
            webView.loadFileURL(page, allowingReadAccessTo: page)
        } catch {
            // Don't open a blank tracker: its first save would replace the file.
            let alert = UIAlertController(title: "Can’t open your saved tracker", message: error.localizedDescription, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Try Again", style: .default) { [weak self] _ in self?.loadTracker() })
            present(alert, animated: true)
        }
    }

    private static func resource(_ name: String, _ ext: String) -> URL {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext) else {
            fatalError("\(name).\(ext) is missing from the app bundle")
        }
        return url
    }

    // MARK: Requests from the page

    private func save(_ json: String) {
        do {
            try store.save(json)
            saveFailureShown = false
        } catch {
            guard !saveFailureShown else { return }
            saveFailureShown = true
            showMessage("Your changes aren’t being saved", error.localizedDescription + "\n\nUse Back up to keep a copy.")
        }
    }

    private func export(_ json: String, name: String) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent((name as NSString).lastPathComponent)
        do {
            try Data(json.utf8).write(to: url, options: .atomic)
        } catch {
            showMessage("Couldn’t create the backup", error.localizedDescription)
            return
        }
        let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        // iPad shows this as a popover, which needs an anchor.
        sheet.popoverPresentationController?.sourceView = view
        sheet.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
        sheet.popoverPresentationController?.permittedArrowDirections = []
        present(sheet, animated: true)
    }

    private func printTracker() {
        webView.evaluateJavaScript("window.dispatchEvent(new Event('beforeprint')); true") { [weak self] _, _ in
            guard let self else { return }
            let info = UIPrintInfo.printInfo()
            info.jobName = "Home Scouting Tracker"
            info.outputType = .general
            let printer = UIPrintInteractionController()
            printer.printInfo = info
            printer.printFormatter = self.webView.viewPrintFormatter()
            let finish: UIPrintInteractionController.CompletionHandler = { [weak self] _, _, _ in
                self?.webView.evaluateJavaScript("window.dispatchEvent(new Event('afterprint')); true")
            }
            if self.traitCollection.userInterfaceIdiom == .pad {
                let anchor = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 1, height: 1)
                printer.present(from: anchor, in: self.view, animated: true, completionHandler: finish)
            } else {
                printer.present(animated: true, completionHandler: finish)
            }
        }
    }

    private func showMessage(_ title: String?, _ message: String, then done: @escaping () -> Void = {}) {
        guard presentedViewController == nil else { return done() }
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in done() })
        present(alert, animated: true)
    }
}

// MARK: - Messages from Bridge.js

extension TrackerViewController: WKScriptMessageHandler {
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        switch type {
        case "save":
            if let json = body["json"] as? String { save(json) }
        case "export":
            if let json = body["json"] as? String, let name = body["name"] as? String { export(json, name: name) }
        case "print":
            printTracker()
        default:
            break
        }
    }
}

/// WKUserContentController retains its handlers; this avoids a retain cycle.
private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    private weak var target: WKScriptMessageHandler?
    init(_ target: WKScriptMessageHandler) { self.target = target }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(controller, didReceive: message)
    }
}

// MARK: - Navigation

extension TrackerViewController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url, !url.isFileURL else { return decisionHandler(.allow) }
        // Everything that isn't the bundled page opens outside the app.
        if action.navigationType == .linkActivated { UIApplication.shared.open(url) }
        decisionHandler(.cancel)
    }

    /// iOS can stop the page's process to free memory, which leaves a blank view.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        loadTracker()
    }
}

// MARK: - alert() and confirm()

extension TrackerViewController: WKUIDelegate {
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping @MainActor () -> Void) {
        showMessage(nil, message, then: completionHandler)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping @MainActor (Bool) -> Void) {
        guard presentedViewController == nil else { return completionHandler(false) }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        // Every confirm() in the tracker guards something that erases data.
        alert.addAction(UIAlertAction(title: "Continue", style: .destructive) { _ in completionHandler(true) })
        present(alert, animated: true)
    }
}
