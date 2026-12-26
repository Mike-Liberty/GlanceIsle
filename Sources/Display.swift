import AppKit

/// Layout uses macOS points. The physical diagonal distinguishes portable 1080p
/// displays from desktop monitors configured to use the same logical size.
struct Display {
    let id: String
    let width: Int
    let height: Int
    let diagonalMM: Double
    let primary: Bool

    var isCompact: Bool {
        guard !primary, width > height, height > 0 else { return false }
        let ratio = Double(width) / Double(height)
        guard (1.55...1.81).contains(ratio) else { return false }
        return (width <= 1366 && height <= 900) || (100...445).contains(diagonalMM)
    }

    static func target(_ displays: [Display], choice: String) -> String? {
        let candidates = displays.filter { !$0.primary && !$0.id.isEmpty }
        guard choice != "window" else { return nil }
        let matches = candidates.filter { choice == "auto" ? $0.isCompact : $0.id == choice }
        guard matches.count == 1, let id = matches.first?.id,
              displays.filter({ $0.id == id }).count == 1 else { return nil }
        return id
    }

    static func connected() -> [(info: Display, screen: NSScreen)] {
        // The first screen owns the menu bar. NSScreen.main follows keyboard focus.
        NSScreen.screens.enumerated().compactMap { index, screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
                  let uuid = CGDisplayCreateUUIDFromDisplayID(number.uint32Value)?.takeRetainedValue() else { return nil }
            let mm = CGDisplayScreenSize(number.uint32Value)
            let physical = mm.width > 0 && mm.height > 0 ? hypot(mm.width, mm.height) : 0
            let info = Display(id: CFUUIDCreateString(nil, uuid) as String,
                               width: Int(screen.frame.width), height: Int(screen.frame.height),
                               diagonalMM: Double(physical), primary: index == 0)
            return (info, screen)
        }
    }
}
