import Foundation

struct Options {
    var theme = "pine"
    var language = "auto"
    var unit = "auto"
    var date = "auto"
    var region = "auto"

    init(_ input: [String: String] = [:]) {
        if let t = input["theme"], ["mist", "midnight"].contains(t) { theme = t }
        if let l = input["language"], ["zh", "en"].contains(l) { language = l }
        if let u = input["unit"], ["C", "F"].contains(u) { unit = u }
        if let d = input["date"], ["ymd", "mdy", "dmy"].contains(d) { date = d }
        if let r = input["region"], Region(rawValue: r) != nil { region = r }
    }

    var chinese: Bool {
        language == "auto" ? Locale.preferredLanguages.first?.hasPrefix("zh") == true : language == "zh"
    }
    var dictionary: [String: String] {
        ["theme": theme, "language": language, "unit": unit, "date": date, "region": region]
    }
}

// Match the selected weather city, never the user's IP address or precise location.
enum Region: String, CaseIterable {
    case cn, hk, sg, gb, na, au, world, off

    static func resolve(_ choice: String, country: String) -> Region {
        if let explicit = Region(rawValue: choice) { return explicit }
        switch country.uppercased() {
        case "CN": return .cn
        case "HK": return .hk
        case "SG": return .sg
        case "GB": return .gb
        case "US", "CA": return .na
        case "AU": return .au
        default: return .world
        }
    }

    func label(zh: Bool) -> String {
        switch self {
        case .cn: return zh ? "中新网" : "CNS"
        case .hk: return "RTHK"
        case .sg: return "CNA"
        case .gb: return "BBC UK"
        case .na: return "BBC US & Canada"
        case .au: return "ABC AU"
        case .world: return "BBC World"
        case .off: return ""
        }
    }

    var feeds: [String] {
        switch self {
        case .cn: return ["china", "world"].map { "https://www.chinanews.com.cn/rss/\($0).xml" }
        case .hk: return ["https://rthk.hk/rthk/news/rss/c_expressnews_clocal.xml"]
        case .sg: return ["https://www.channelnewsasia.com/api/v1/rss-outbound-feed?_format=xml&category=10416"]
        case .gb: return ["https://feeds.bbci.co.uk/news/uk/rss.xml"]
        case .na: return ["https://feeds.bbci.co.uk/news/world/us_and_canada/rss.xml"]
        case .au: return ["https://www.abc.net.au/news/feed/51120/rss.xml"]
        case .world: return ["https://feeds.bbci.co.uk/news/world/rss.xml"]
        case .off: return []
        }
    }
}
