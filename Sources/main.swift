import AppKit
import CoreGraphics
import ServiceManagement
import WebKit
import OSLog

private let log = Logger(subsystem: "io.github.mike-liberty.GlanceIsle", category: "display")

private struct City {
    let name: String
    let latitude: Double
    let longitude: Double
    let admin1: String
    let country: String
    let code: String

    init?(dictionary: [String: Any]) {
        guard let name = dictionary["name"] as? String,
              let latitude = dictionary["latitude"] as? Double,
              let longitude = dictionary["longitude"] as? Double,
              (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        admin1 = dictionary["admin1"] as? String ?? ""
        code = dictionary["country_code"] as? String ?? (["中国", "China"].contains(dictionary["country"] as? String ?? "") ? "CN" : "")
        country = dictionary["country"] as? String ?? ""
    }

    var dictionary: [String: Any] {
        ["name": name, "latitude": latitude, "longitude": longitude, "admin1": admin1, "country": country, "country_code": code]
    }

    static let shanghai = City(dictionary: ["name": "上海", "latitude": 31.2304, "longitude": 121.4737, "country": "中国", "country_code": "CN"])!
}

private final class DeskWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

private final class Desk: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    private let preferences = UserDefaults.standard
    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 18
        return URLSession(configuration: config)
    }()
    private lazy var city = preferences.dictionary(forKey: "weatherCity").flatMap(City.init) ?? .shanghai
    private lazy var options = Options(preferences.dictionary(forKey: "options") as? [String: String] ?? [:])
    private var zh: Bool { options.chinese }
    private var searchResults: [City] = []
    private var searchTask: URLSessionDataTask?
    private var weatherTask: URLSessionDataTask?
    private var searchID = UUID()
    private var weatherID = UUID()
    private var refreshTimer: Timer?
    private var nightTimer: Timer?
    private var window: NSWindow!
    private var web: WKWebView!
    private let news = NewsFeed()
    private let strip = NewsStrip(frame: .zero)
    private var tickerExtras = [String]()
    private var ready = false
    private var screensAsleep = false
    private lazy var schedule = preferences.dictionary(forKey: "nightSchedule").flatMap(NightSchedule.init) ?? NightSchedule()
    private let backlight = Backlight()
    private var displayUUID: String?
    private var forceWindow = CommandLine.arguments.contains("--windowed")
    private var displayChoice: String {
        forceWindow ? "window" : preferences.string(forKey: "displayChoice") ?? "auto"
    }
    private var dimmingRequest: DimmingRequest?
    private var dimmingGeneration = UUID()
    private var preview: (level: Int, until: Date)?
    private var softwareOpacity = 0.0

    func applicationDidFinishLaunching(_ notification: Notification) {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.add(self, name: "desk")
        web = WKWebView(frame: .zero, configuration: configuration)
        web.navigationDelegate = self
        web.underPageBackgroundColor = NSColor(srgbRed: 17/255, green: 23/255, blue: 18/255, alpha: 1)
        web.enclosingScrollView?.hasVerticalScroller = false

        window = DeskWindow(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        window.title = "GlanceIsle"
        window.backgroundColor = web.underPageBackgroundColor
        window.isReleasedWhenClosed = false
        window.isExcludedFromWindowsMenu = true
        let host = NSView(frame: window.contentLayoutRect)
        host.wantsLayer = true
        window.contentView = host
        web.frame = host.bounds
        web.autoresizingMask = [.width, .height]
        host.addSubview(web)
        host.addSubview(strip)
        reposition()
        guard let page = Bundle.main.url(forResource: "index", withExtension: "html") else {
            NSApp.terminate(nil)
            return
        }
        web.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
        NotificationCenter.default.addObserver(self, selector: #selector(reposition), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        let workspaceEvents = NSWorkspace.shared.notificationCenter
        workspaceEvents.addObserver(self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
        workspaceEvents.addObserver(self, selector: #selector(screenPowerChanged(_:)), name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspaceEvents.addObserver(self, selector: #selector(screenPowerChanged(_:)), name: NSWorkspace.screensDidWakeNotification, object: nil)
        workspaceEvents.addObserver(self, selector: #selector(motionChanged), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 15 * 60, repeats: true) { [weak self] _ in
            self?.refreshWeather()
            self?.refreshNews()
        }
        refreshTimer?.tolerance = 60

        nightTimer = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
            self?.updateNight()
        }
        nightTimer?.tolerance = 3
        RunLoop.main.add(nightTimer!, forMode: .common)

    }

    private func setupMenu() {
        let menu = NSMenu()
        let root = NSMenuItem()
        let actions = NSMenu(title: "GlanceIsle")
        let settings = NSMenuItem(title: zh ? "小屏设置…" : "Settings…", action: #selector(openNightSettings), keyEquivalent: ",")
        settings.target = self
        actions.addItem(settings)
        let cityItem = NSMenuItem(title: zh ? "切换天气城市…" : "Change weather city…", action: #selector(openCitySettings), keyEquivalent: "")
        cityItem.target = self
        actions.addItem(cityItem)
        actions.addItem(.separator())
        actions.addItem(withTitle: zh ? "隐藏晴屿" : "Hide GlanceIsle", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        actions.addItem(.separator())
        actions.addItem(withTitle: zh ? "退出晴屿" : "Quit GlanceIsle", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        root.submenu = actions
        menu.addItem(root)
        let displayItem = NSMenuItem(title: zh ? "显示器" : "Display", action: nil, keyEquivalent: "")
        let displayMenu = NSMenu(title: displayItem.title)
        func add(_ title: String, _ choice: String) {
            let item = NSMenuItem(title: title, action: #selector(selectDisplay(_:)), keyEquivalent: "")
            item.representedObject = choice
            item.target = self
            item.state = displayChoice == choice ? .on : .off
            displayMenu.addItem(item)
        }
        add(zh ? "自动识别小副屏" : "Auto-detect small display", "auto")
        add(zh ? "窗口模式" : "Windowed", "window")
        let attached = Display.connected()
        let secondary = attached.filter { !$0.info.primary }
        if !secondary.isEmpty { displayMenu.addItem(.separator()) }
        for (i, pair) in secondary.enumerated() {
            let info = pair.info
            let name = pair.screen.localizedName
            add("\(i + 1) · \(name)  (\(info.width) × \(info.height))", info.id)
        }
        displayItem.submenu = displayMenu
        menu.addItem(displayItem)
        NSApp.mainMenu = menu
    }

    @objc private func selectDisplay(_ sender: NSMenuItem) {
        guard let choice = sender.representedObject as? String else { return }
        forceWindow = false
        preferences.set(choice, forKey: "displayChoice")
        reposition()
    }

    @objc private func reposition() {
        let connected = Display.connected()
        let target = Display.target(connected.map(\.info), choice: displayChoice)
        let previous = displayUUID
        if let previous, previous != target {
            // Restore the old monitor before applying the schedule to another.
            backlight.apply(DimmingRequest(display: previous, level: nil)) { _ in }
        }
        displayUUID = target
        if let target, let display = connected.first(where: { $0.info.id == target })?.screen {
            window.contentMinSize = .zero
            window.styleMask = [.borderless]
            window.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            window.hasShadow = false
            window.isMovable = false
            window.setFrame(display.frame, display: true)
            if !NSApp.isHidden { window.orderFrontRegardless() }
        } else if let display = NSScreen.screens.first {
            let keepFrame = window.styleMask.contains(.titled) &&
                NSScreen.screens.contains { $0.visibleFrame.intersection(window.frame).width > 160 &&
                    $0.visibleFrame.contains(CGPoint(x: window.frame.midX, y: window.frame.maxY - 12)) }
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.level = .normal
            window.collectionBehavior = [.managed]
            window.hasShadow = true
            window.isMovable = true
            window.contentMinSize = NSSize(width: 480, height: 270)
            if !keepFrame {
                let area = display.visibleFrame
                let width = min(960, area.width - 40, (area.height - 75) * 16 / 9)
                let size = NSSize(width: width, height: width * 9 / 16)
                let content = NSRect(x: area.midX - size.width / 2, y: area.midY - size.height / 2,
                                     width: size.width, height: size.height)
                window.setFrame(window.frameRect(forContentRect: content), display: true)
            }
            if !NSApp.isHidden && !window.isMiniaturized { window.orderFront(nil) }
        }
        setupMenu()
        updateNight()
    }

    @objc private func openCitySettings() {
        window.makeKeyAndOrderFront(nil)
        send(["type": "citySettings"])
    }

    @objc private func openNightSettings() {
        window.makeKeyAndOrderFront(nil)
        send(["type": "openNightSettings"])
    }

    @objc private func screenPowerChanged(_ notification: Notification) {
        screensAsleep = notification.name == NSWorkspace.screensDidSleepNotification
        updateStrip()
        if !screensAsleep { refreshWeather(); refreshNews() }
        send(["type": "screensAsleep", "value": screensAsleep])
    }

    @objc private func motionChanged() {
        strip.rebuild()
    }

    private func updateStrip() {
        strip.update(news.current, extras: tickerExtras, paused: screensAsleep || strip.isHidden,
                     china: news.region == .cn, zh: zh, theme: options.theme)
    }

    private func showHeadlines() {
        send(["type": "newsSource", "label": news.current.isEmpty ? "" : news.region.label(zh: zh)])
        updateStrip()
    }

    private func refreshNews() {
        news.switchTo(Region.resolve(options.region, country: city.code))
        showHeadlines()
        guard !screensAsleep else { return }
        news.refresh(session: session) { [weak self] in self?.showHeadlines() }
    }

    private func sendOptions() {
        let fahrenheit = MeasurementFormatter()
        fahrenheit.locale = .current
        fahrenheit.unitOptions = .naturalScale
        let usesF = fahrenheit.string(from: Measurement(value: 10, unit: UnitTemperature.celsius)).contains("F")
        send(["type": "options", "options": options.dictionary, "zh": zh, "fahrenheit": usesF])
    }

    @objc private func wake() {
        reposition()
        updateNight(force: true)
        send(["type": "wake"])
        refreshWeather()
        refreshNews()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationDidBecomeActive(_ notification: Notification) {
        send(loginMessage(type: "login"))
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let displayUUID { backlight.restoreBeforeExit(display: displayUUID) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows { reposition() }
        window.makeKeyAndOrderFront(nil)
        return true
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        ready = false
        webView.reload()
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(navigationAction.request.url == Bundle.main.url(forResource: "index", withExtension: "html") ? .allow : .cancel)
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let payload = message.body as? [String: Any], let type = payload["type"] as? String else { return }
        switch type {
        case "ready":
            ready = true
            if screensAsleep { send(["type": "screensAsleep", "value": true]) }
            sendOptions()
            showCity()
            send(["type": "dimming", "opacity": softwareOpacity])
            refreshWeather(force: true)
            refreshNews()
        case "stripLayout":
            guard let x = payload["x"] as? Double, let y = payload["y"] as? Double,
                  let width = payload["width"] as? Double, let height = payload["height"] as? Double,
                  let hidden = payload["hidden"] as? Bool, width > 0, height > 0 else { return }
            strip.frame = NSRect(x: x, y: y, width: width, height: height)
            strip.isHidden = hidden
            updateStrip()
        case "tickerExtras":
            guard let items = payload["items"] as? [String] else { return }
            tickerExtras = items
            updateStrip()
        case "search":
            guard let query = payload["query"] as? String, (2...100).contains(query.count) else { return }
            search(query)
        case "select":
            guard let index = payload["index"] as? Int, searchResults.indices.contains(index) else { return }
            city = searchResults[index]
            preferences.set(city.dictionary, forKey: "weatherCity")
            showCity()
            refreshWeather(force: true)
            refreshNews()
        case "nightSettings":
            var message = loginMessage(type: "nightSettings")
            message["schedule"] = schedule.dictionary
            send(message)
        case "theme":
            guard let id = payload["theme"] as? String, ["pine","mist","midnight"].contains(id) else { return }
            options.theme = id
            preferences.set(options.dictionary, forKey: "options")
            updateStrip()
        case "setNight":
            guard let updated = NightSchedule(dictionary: payload) else { return }
            if let values = payload["options"] as? [String: String] {
                let previous = news.region
                options = Options(values)
                preferences.set(options.dictionary, forKey: "options")
                sendOptions()
                setupMenu()
                if previous == Region.resolve(options.region, country: city.code) { showHeadlines() }
                else { refreshNews() }
            }
            schedule = updated
            preferences.set(schedule.dictionary, forKey: "nightSchedule")
            preview = nil
            updateNight()
        case "previewNight":
            guard let level = payload["level"] as? Int, (5...60).contains(level) else { return }
            preview = (level, Date().addingTimeInterval(8))
            updateNight()
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in self?.updateNight() }
        case "setLogin":
            guard let enabled = payload["enabled"] as? Bool else { return }
            setLogin(enabled: enabled)
        case "attribution":
            NSWorkspace.shared.open(URL(string: "https://open-meteo.com/")!)
        case "showLoginSettings":
            SMAppService.openSystemSettingsLoginItems()
        case "quit":
            NSApp.terminate(nil)
        default:
            break
        }
    }

    private func updateNight(force: Bool = false) {
        let now = Date()
        if let preview, preview.until <= now { self.preview = nil }
        let level = preview?.level ?? schedule.brightness(at: now)
        let request = DimmingRequest(display: displayUUID ?? "", level: level)
        guard force || request != dimmingRequest else { return }
        dimmingRequest = request
        let generation = UUID()
        dimmingGeneration = generation
        guard !request.display.isEmpty else {
            setSoftwareOpacity(level.map { 1 - Double($0) / 100 } ?? 0)
            return
        }
        if level == nil { setSoftwareOpacity(0) }
        backlight.apply(request) { [weak self] success in
            guard let self, self.dimmingGeneration == generation else { return }
            if !success { log.notice("Hardware backlight adjustment could not be verified") }
            let opacity = !success ? level.map { 1 - Double($0) / 100 } ?? 0 : 0
            self.setSoftwareOpacity(opacity)
        }
    }

    private func setSoftwareOpacity(_ opacity: Double) {
        softwareOpacity = opacity
        strip.alphaValue = 1 - opacity
        send(["type": "dimming", "opacity": opacity])
    }

    private func loginMessage(type: String, error: String? = nil) -> [String: Any] {
        let status: String
        switch SMAppService.mainApp.status {
        case .enabled: status = "enabled"
        case .requiresApproval: status = "requiresApproval"
        case .notRegistered: status = "notRegistered"
        case .notFound: status = "notFound"
        @unknown default: status = "unknown"
        }
        var message: [String: Any] = ["type": type, "status": status]
        if let error { message["error"] = error }
        return message
    }

    private func setLogin(enabled: Bool) {
        let service = SMAppService.mainApp
        var failure: String?
        do {
            if enabled {
                if service.status != .enabled && service.status != .requiresApproval { try service.register() }
            } else if service.status == .enabled || service.status == .requiresApproval {
                try service.unregister()
            }
        } catch {
            log.error("Login item update failed: \(error.localizedDescription, privacy: .public)")
            failure = zh ? "无法更新自动打开设置，请稍后再试。" : "Could not update login settings. Try again."
        }
        let message = loginMessage(type: "login", error: failure)
        let status = message["status"] as? String ?? "unknown"
        log.notice("Login item status: \(status, privacy: .public)")
        send(message)
    }

    private func send(_ message: [String: Any]) {
        guard ready, let data = try? JSONSerialization.data(withJSONObject: message),
              let json = String(data: data, encoding: .utf8) else { return }
        web.evaluateJavaScript("window.glanceIsle.receive(\(json))") { _, error in
            if let error { log.error("Dashboard render error: \(error.localizedDescription, privacy: .public)") }
        }
    }

    private func showCity() {
        var location = city.dictionary
        if city.name == "上海" { location["name"] = zh ? "上海" : "Shanghai" }
        var message: [String: Any] = ["type": "city", "city": location]
        if let cached = preferences.dictionary(forKey: "lastWeather"),
           let place = cached["city"] as? [String: Any],
           let cachedCity = City(dictionary: place), cachedCity.latitude == city.latitude, cachedCity.longitude == city.longitude,
           let savedAt = cached["savedAt"] as? Double, Date().timeIntervalSince1970 - savedAt < 24 * 3600 {
            if let data = cached["data"] as? Data {
                message["weather"] = try? JSONSerialization.jsonObject(with: data)
            }
            message["savedAt"] = savedAt
        }
        send(message)
    }

    private func fetch(host: String, path: String, query: [String: String], completion: @escaping ([String: Any]?) -> Void) -> URLSessionDataTask {
        var address = URLComponents()
        address.scheme = "https"
        address.host = host
        address.path = path
        address.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        let task = session.dataTask(with: address.url!) { data, response, _ in
            let responseCode = (response as? HTTPURLResponse)?.statusCode
            let object = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            DispatchQueue.main.async { completion(responseCode == 200 ? object : nil) }
        }
        task.resume()
        return task
    }

    private var lastWeatherAttempt = Date.distantPast

    private func refreshWeather(force: Bool = false) {
        guard !screensAsleep, force || Date().timeIntervalSince(lastWeatherAttempt) >= 60 else { return }
        lastWeatherAttempt = Date()
        weatherTask?.cancel()
        let id = UUID()
        weatherID = id
        weatherTask = fetch(host: "api.open-meteo.com", path: "/v1/forecast", query: [
            "latitude": String(city.latitude),
            "longitude": String(city.longitude),
            "current": "temperature_2m,weather_code,is_day,apparent_temperature",
            "daily": "temperature_2m_min,temperature_2m_max,sunrise,sunset",
            "forecast_days": "1",
            "timezone": "auto"
        ]) { [weak self] data in
            guard let self, weatherID == id else { return }
            guard let data, let current = data["current"] as? [String: Any],
                  current["temperature_2m"] is NSNumber, current["time"] is String else {
                send(["type": "weather"])
                log.notice("Weather unavailable")
                return
            }
            let savedAt = Date().timeIntervalSince1970
            if let encoded = try? JSONSerialization.data(withJSONObject: data) {
                preferences.set(["city": city.dictionary, "data": encoded, "savedAt": savedAt], forKey: "lastWeather")
            }
            send(["type": "weather", "data": data, "savedAt": savedAt])
            log.info("Weather updated")
        }
    }

    private func search(_ query: String) {
        searchTask?.cancel()
        searchResults = []
        let id = UUID()
        searchID = id
        searchTask = fetch(host: "geocoding-api.open-meteo.com", path: "/v1/search", query: [
            "name": query, "count": "5", "language": zh ? "zh" : "en", "format": "json"
        ]) { [weak self] data in
            guard let self, searchID == id else { return }
            searchResults = (data?["results"] as? [[String: Any]] ?? []).compactMap(City.init)
            send(["type": "search", "query": query, "error": data == nil, "cities": searchResults.map(\.dictionary)])
        }
    }
}

let app = NSApplication.shared
private let desk = Desk()
app.delegate = desk
app.setActivationPolicy(.regular)
app.run()
