import Foundation

@main
struct Checks {
    static func main() {
        let main = Display(id: "main", width: 1280, height: 720, diagonalMM: 305, primary: true)
        let large = Display(id: "large", width: 1920, height: 1080, diagonalMM: 610, primary: false)
        let portable = Display(id: "portable", width: 1920, height: 1080, diagonalMM: 395, primary: false)
        precondition(Display.target([main], choice: "auto") == nil)
        precondition(Display.target([main, large], choice: "auto") == nil)
        precondition(Display.target([main, large], choice: "large") == "large")
        precondition(Display.target([main, large], choice: "main") == nil)
        precondition(Display.target([main, portable], choice: "auto") == "portable")
        for (w, h) in [(800,480), (1024,600), (1280,720), (1280,800)] {
            let small = Display(id: "aux", width: w, height: h, diagonalMM: 0, primary: false)
            precondition(Display.target([main, large, small], choice: "auto") == "aux")
            precondition(Display.target([main, small, portable], choice: "auto") == nil)
            precondition(Display.target([main, small, portable], choice: "aux") == "aux")
            precondition(Display.target([main, small], choice: "window") == nil)
            precondition(Display.target([main, small], choice: "large") == nil)
            precondition(Display.target([main, small, small], choice: "aux") == nil)
        }
        let at = Date(timeIntervalSince1970: 1_800_000_000)
        func item(_ text: String, _ offset: Int, _ world: Bool = false) -> Headline {
            Headline(title: text, date: at.addingTimeInterval(Double(offset)), international: world)
        }
        let items = [item("A", 0), item("A", -10), item("B", -10), item("C", -20, true),
                     item("old", -86401), item("future", 301)]
        precondition(Headline.select(items, now: at).map(\.title) == ["A","C","B"])
        precondition(Headline.select(items, now: at, balanced: false).map(\.title) == ["A","B","C"])
        let xml = """
        <rss><channel><item><title><![CDATA[ One   two ]]></title>
        <pubDate>Fri, 25 Dec 2026 21:14:56 GMT</pubDate></item></channel></rss>
        """
        precondition(FeedParser().parse(Data(xml.utf8)).first?.title == "One two")
        precondition(FeedParser().parse(Data(repeating: 0, count: 524289)).isEmpty)
        precondition(FeedParser().parse(Data("<broken>".utf8)).isEmpty)
        precondition(Region.resolve("auto", country: "hk") == .hk)
        precondition(Region.resolve("auto", country: "CA") == .na)
        precondition(Region.resolve("auto", country: "") == .world)
        precondition(Region.resolve("cn", country: "US") == .cn)
        precondition(Region.resolve("off", country: "GB").feeds.isEmpty)
        precondition(Options(["region":"invalid","unit":"invalid"]).unit == "auto")
        for theme in ["pine", "mist", "midnight"] {
            let chosen = ["theme":theme, "language":"en", "unit":"F", "date":"dmy", "region":"na"]
            precondition(Options(chosen).dictionary == chosen)
        }
        precondition(Options(["theme":"unknown"]).theme == "pine")
        precondition(Region.allCases.allSatisfy { $0.feeds.count <= 2 && $0.feeds.allSatisfy { $0.hasPrefix("https://") } })
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        var schedule = NightSchedule()
        precondition(schedule.brightness(at: at) == nil)
        schedule.enabled = true
        for hour in [22,23,0,6,7] {
            let date = Date(timeIntervalSince1970: Double(hour * 3600))
            precondition(schedule.brightness(at: date, calendar: calendar) == ([23,0,6].contains(hour) ? 20 : nil))
        }
        print("Offline checks passed")
        if CommandLine.arguments.contains("--feeds") {
            for region in Region.allCases {
                for link in region.feeds {
                    guard let url = URL(string: link), let data = try? Data(contentsOf: url) else {
                        print(region.rawValue, "unavailable")
                        continue
                    }
                    let entries = FeedParser().parse(data)
                    let selected = Headline.select(entries, balanced: region == .cn)
                    print(region.rawValue, data.count, "bytes", entries.count, "parsed", selected.count, "current")
                }
            }
        }
    }
}
