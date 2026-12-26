import Cocoa
import WebKit

// Run the bundled dashboard in WebKit without using a network or changing displays.
@main
final class Layout: NSObject, WKNavigationDelegate {
    private let sizes = [(800,480), (1024,600), (1280,720), (1280,800), (1920,1080),
                         (1366,768), (2560,1440), (960,540)]
    private let view = WKWebView(frame: CGRect(x: 0, y: 0, width: 800, height: 480))
    private let checks = try! String(contentsOfFile: "Tests/Layout.js", encoding: .utf8)
    private var index = 0

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        let test = Layout()
        test.view.navigationDelegate = test
        let page = URL(fileURLWithPath: "Web/index.html")
        test.view.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
        DispatchQueue.main.asyncAfter(deadline: .now() + 30) { print("Layout test timed out"); exit(1) }
        withExtendedLifetime(test) { app.run() }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { checkNext() }

    private func checkNext() {
        if index == sizes.count { exit(0) }
        let (width, height) = sizes[index]
        view.setFrameSize(NSSize(width: width, height: height))
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            self.view.evaluateJavaScript(self.checks) { result, error in
                let expected = "\(width)x\(height)"
                guard error == nil, result as? String == expected else {
                    print("FAIL", expected, error?.localizedDescription ?? String(describing: result))
                    if let error { print((error as NSError).userInfo) }
                    exit(1)
                }
                print("PASS", expected, "× 3 themes × 2 languages")
                self.index += 1
                self.checkNext()
            }
        }
    }
}
