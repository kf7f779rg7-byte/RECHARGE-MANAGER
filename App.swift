import UIKit
import WebKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = ShopController()
        window?.makeKeyAndVisible()
        return true
    }
}

class ShopController: UIViewController, WKScriptMessageHandlerWithReply {
    var web: WKWebView!
    let file = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("data.json")

    override func viewDidLoad() {
        super.viewDidLoad()
        let config = WKWebViewConfiguration()
        config.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "app")
        web = WKWebView(frame: view.bounds, configuration: config)
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        web.scrollView.contentInsetAdjustmentBehavior = .never
        view.addSubview(web)
        let page = Bundle.main.url(forResource: "index", withExtension: "html")!
        web.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
    }

    // Stops with an error if the data file exists but cannot be read, so it is never overwritten.
    func load() throws -> [String: Any] {
        if !FileManager.default.fileExists(atPath: file.path) { return [:] }
        let data = try Data(contentsOf: file)
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return object
    }

    func store(_ entries: [String: Any]) throws {
        try JSONSerialization.data(withJSONObject: entries).write(to: file, options: .atomic)
    }

    func userContentController(_ controller: WKUserContentController,
                               didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        guard let body = message.body as? [String: Any], let cmd = body["cmd"] as? String else {
            return replyHandler(nil, "bad request")
        }
        do {
            var entries = try load()
            switch cmd {
            case "list":
                let data = try JSONSerialization.data(withJSONObject: entries)
                return replyHandler(String(data: data, encoding: .utf8), nil)
            case "set":
                guard let id = body["id"] as? String, let json = body["data"] as? String else {
                    return replyHandler(nil, "bad request")
                }
                entries[id] = try JSONSerialization.jsonObject(with: Data(json.utf8))
                try store(entries)
            case "delete":
                guard let id = body["id"] as? String else { return replyHandler(nil, "bad request") }
                entries.removeValue(forKey: id)
                try store(entries)
            case "share":
                guard let name = body["filename"] as? String, let text = body["data"] as? String else {
                    return replyHandler(nil, "bad request")
                }
                let url = FileManager.default.temporaryDirectory
                    .appendingPathComponent((name as NSString).lastPathComponent)
                try text.write(to: url, atomically: true, encoding: .utf8)
                let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
                sheet.popoverPresentationController?.sourceView = view
                present(sheet, animated: true)
            default:
                return replyHandler(nil, "unknown command")
            }
            replyHandler("ok", nil)
        } catch {
            replyHandler(nil, error.localizedDescription)
        }
    }
}
