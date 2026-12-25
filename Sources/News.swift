import AppKit
import QuartzCore
import OSLog

struct Headline: Codable, Equatable {
    let title: String
    let date: Date
    let international: Bool

    static func select(_ items: [Headline], now: Date = Date(), balanced: Bool = true) -> [Headline] {
        let recent = items.filter { (-300...86400).contains(now.timeIntervalSince($0.date)) }
        var seen = Set<String>()
        let unique = recent.filter { seen.insert($0.title).inserted }
        if !balanced { return Array(unique.prefix(8)) }
        let local = unique.filter { !$0.international }.prefix(4)
        let world = unique.filter { $0.international }.prefix(4)
        var result = [Headline]()
        for index in 0..<max(local.count, world.count) {
            if index < local.count { result.append(local[index]) }
            if index < world.count { result.append(world[index]) }
        }
        return result
    }
}

final class FeedParser: NSObject, XMLParserDelegate {
    private let dateFormat: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss Z"
        return formatter
    }()
    private var fields: [String: String] = [:]
    private var field: String?
    private var insideItem = false
    private var items: [Headline] = []

    func parse(_ data: Data) -> [Headline] {
        guard data.count <= 512 * 1024, data.range(of: Data("<!DOCTYPE".utf8)) == nil else { return [] }
        items.removeAll()
        insideItem = false
        let parser = XMLParser(data: data)
        parser.shouldResolveExternalEntities = false
        parser.delegate = self
        return parser.parse() ? items : []
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes: [String: String]) {
        if name == "item" {
            fields.removeAll(keepingCapacity: true)
            insideItem = true
        }
        if items.count >= 100 { field = nil; return }
        field = insideItem && ["title", "link", "pubDate"].contains(name) ? name : nil
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if let field, fields[field, default: ""].utf8.count < 4096 { fields[field, default: ""] += string }
    }

    func parser(_ parser: XMLParser, foundCDATA block: Data) {
        self.parser(parser, foundCharacters: String(decoding: block, as: UTF8.self))
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName qName: String?) {
        field = nil
        guard name == "item" else { return }
        insideItem = false
        guard let raw = fields["title"],
              let date = dateFormat.date(from: fields["pubDate"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "") else { return }
        let title = raw.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        guard !title.isEmpty, title.count <= 120 else { return }
        let section = fields["link"].flatMap(URL.init(string:))?.pathComponents.dropFirst().first
        items.append(Headline(title: title, date: date, international: section == "gj" || section == "world"))
    }
}

// All state changes run on the main queue. Discard late replies after a region change.
final class NewsFeed {
    private var generation = UUID()
    private var tasks: [URLSessionDataTask] = []
    private var lastAttempt = Date.distantPast
    private(set) var region = Region.off
    private(set) var articles: [Headline] = []
    private var cacheKey: String { "headlines." + region.rawValue }
    var current: [Headline] { Headline.select(articles, balanced: region == .cn) }

    func switchTo(_ target: Region) {
        guard target != region else { return }
        generation = UUID()
        tasks.forEach { $0.cancel() }
        tasks.removeAll()
        lastAttempt = .distantPast
        region = target
        articles = UserDefaults.standard.data(forKey: cacheKey).flatMap {
            try? JSONDecoder().decode([Headline].self, from: $0)
        } ?? []
        articles = current
    }

    func refresh(session: URLSession, completion: @escaping () -> Void) {
        guard region != .off, tasks.isEmpty, Date().timeIntervalSince(lastAttempt) >= 60 else { return }
        lastAttempt = Date()
        let token = generation
        let feeds = region.feeds
        let group = DispatchGroup()
        var sections = [String: [Headline]]()
        for source in feeds {
            guard let url = URL(string: source) else { continue }
            group.enter()
            let task = session.dataTask(with: url) { data, response, _ in
                let ok = (response as? HTTPURLResponse)?.statusCode == 200
                let records = ok ? data.map { FeedParser().parse($0) } ?? [] : []
                DispatchQueue.main.async {
                    sections[source] = records
                    group.leave()
                }
            }
            tasks.append(task)
            task.resume()
        }
        group.notify(queue: .main) { [weak self] in
            guard let self, generation == token else { return }
            tasks.removeAll()
            let fresh = feeds.flatMap { sections[$0] ?? [] }
            let next = Headline.select(fresh + articles, balanced: region == .cn)
            if articles != next, let data = try? JSONEncoder().encode(next) {
                UserDefaults.standard.set(data, forKey: cacheKey)
            }
            articles = next
            completion()
        }
    }
}

// Only the text moves. Core Animation reuses the rendered headlines between updates.
final class NewsStrip: NSView {
    private let strip = CAReplicatorLayer()
    private var entries = [String]()
    private var pageTimer: Timer?
    private var paused = false
    private var theme = "pine"
    private let timestamp: DateFormatter = {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = .autoupdatingCurrent
        format.dateFormat = "HH:mm"
        return format
    }()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        layer?.addSublayer(strip)
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
    }

    required init?(coder: NSCoder) { nil }

    func update(_ articles: [Headline], extras: [String], paused: Bool, china: Bool, zh: Bool, theme: String) {
        let headlines = articles.map { item in
            let section = china ? (item.international ? (zh ? "国际" : "World") : (zh ? "国内" : "China")) : ""
            let day = Calendar.current.isDateInToday(item.date) ? "" : (zh ? "昨日 " : "Yesterday ")
            return section + "  " + day + timestamp.string(from: item.date) + "   " + item.title
        }
        let newEntries = headlines + extras
        guard entries != newEntries || self.paused != paused || self.theme != theme else { return }
        self.theme = theme
        entries = newEntries
        self.paused = paused
        setAccessibilityLabel(entries.joined(separator: "。"))
        rebuild()
    }

    override func setFrameSize(_ newSize: NSSize) {
        let changed = newSize != frame.size
        super.setFrameSize(newSize)
        if changed { rebuild() }
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        rebuild()
    }

    func rebuild() {
        pageTimer?.invalidate()
        pageTimer = nil
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        strip.removeAllAnimations()
        strip.sublayers = nil
        strip.instanceCount = 1
        guard !paused, !entries.isEmpty, bounds.width > 0, bounds.height > 0 else { return }
        let scale = bounds.height / 50
        let font = NSFont.systemFont(ofSize: 23 * scale, weight: .medium)
        let color: NSColor
        switch theme {
        case "mist": color = NSColor(srgbRed: 0.09, green: 0.20, blue: 0.32, alpha: 1)
        case "midnight": color = NSColor(srgbRed: 0.79, green: 0.90, blue: 0.97, alpha: 1)
        default: color = NSColor(srgbRed: 0.93, green: 0.89, blue: 0.77, alpha: 1)
        }
        let reduce = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let height = ceil(font.ascender - font.descender + font.leading)
        var width: CGFloat = 0
        var lines = [CATextLayer]()
        for value in entries {
            let text = NSAttributedString(string: value + (reduce ? "" : "　 ◆　 "),
                                          attributes: [.font: font, .foregroundColor: color])
            let line = CATextLayer()
            line.contentsScale = window?.backingScaleFactor ?? 1
            line.string = text
            line.truncationMode = .end
            let lineWidth = reduce ? bounds.width - 20 * scale : ceil(text.size().width) + 2
            line.frame = CGRect(x: reduce ? 10 * scale : width, y: floor((bounds.height - height) / 2),
                                width: lineWidth, height: height)
            line.isHidden = reduce && !lines.isEmpty
            strip.addSublayer(line)
            lines.append(line)
            width += lineWidth
        }
        strip.frame = NSRect(x: 0, y: 0, width: width, height: bounds.height)
        if reduce {
            var index = 0
            pageTimer = Timer.scheduledTimer(withTimeInterval: 12, repeats: true) { _ in
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                lines[index].isHidden = true
                index = (index + 1) % lines.count
                lines[index].isHidden = false
                CATransaction.commit()
            }
            return
        }
        strip.instanceCount = Int(ceil(bounds.width / width)) + 1
        strip.instanceTransform = CATransform3DMakeTranslation(width, 0, 0)
        let scroll = CABasicAnimation(keyPath: "transform.translation.x")
        scroll.fromValue = 0
        scroll.toValue = -width
        scroll.duration = width / (40 * scale)
        scroll.repeatCount = .infinity
        scroll.timingFunction = CAMediaTimingFunction(name: .linear)
        strip.add(scroll, forKey: "scroll")
    }
}
