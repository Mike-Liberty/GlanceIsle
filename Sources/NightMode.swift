import Foundation
import OSLog

struct NightSchedule {
    var enabled = false
    var start = "23:00"
    var end = "07:00"
    var level = 20

    init() {}

    init?(dictionary: [String: Any]) {
        guard let enabled = dictionary["enabled"] as? Bool,
              let start = dictionary["start"] as? String,
              let end = dictionary["end"] as? String,
              let startMinute = Self.minutes(start), let endMinute = Self.minutes(end),
              !enabled || startMinute != endMinute,
              let level = dictionary["level"] as? Int, (5...60).contains(level) else { return nil }
        self.enabled = enabled
        self.start = start
        self.end = end
        self.level = level
    }

    var dictionary: [String: Any] {
        ["enabled": enabled, "start": start, "end": end, "level": level]
    }

    func brightness(at date: Date, calendar: Calendar = .autoupdatingCurrent) -> Int? {
        guard enabled, let from = Self.minutes(start), let to = Self.minutes(end) else { return nil }
        let time = calendar.dateComponents([.hour, .minute], from: date)
        guard let hour = time.hour, let minute = time.minute else { return nil }
        let now = hour * 60 + minute
        let isNight = from < to ? now >= from && now < to : now >= from || now < to
        return isNight ? level : nil
    }

    private static func minutes(_ time: String) -> Int? {
        let parts = time.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2, parts.allSatisfy({ $0.count == 2 }),
              let hour = Int(parts[0]), (0...23).contains(hour),
              let minute = Int(parts[1]), (0...59).contains(minute) else { return nil }
        return hour * 60 + minute
    }
}

struct DimmingRequest: Equatable {
    let display: String
    let level: Int?
}

final class Backlight {
    private let queue = DispatchQueue(label: "io.github.mike-liberty.GlanceIsle.backlight")
    private let defaults = UserDefaults.standard
    private let savedValuesKey = "daytimeBacklightByDisplay"
    private let log = Logger(subsystem: "io.github.mike-liberty.GlanceIsle", category: "backlight")

    func apply(_ request: DimmingRequest, completion: @escaping (Bool) -> Void) {
        queue.async {
            let success = self.adjust(request)
            DispatchQueue.main.async { completion(success) }
        }
    }

    func restoreBeforeExit(display: String) {
        queue.sync { _ = adjust(DimmingRequest(display: display, level: nil)) }
    }

    private func adjust(_ request: DimmingRequest) -> Bool {
        var saved = defaults.dictionary(forKey: savedValuesKey) ?? [:]
        let baseline = saved[request.display] as? Int
        guard let level = request.level else {
            guard let baseline else { return true }
            guard change(to: baseline, display: request.display) else { return false }
            saved.removeValue(forKey: request.display)
            defaults.set(saved, forKey: savedValuesKey)
            log.info("Restored display backlight to \(baseline, privacy: .public)")
            return true
        }

        guard let current = read("get", display: request.display),
              let maximum = read("max", display: request.display), maximum > 0 else { return false }
        let daytime = baseline ?? current
        let target = min(daytime, max(1, Int((Double(maximum) * Double(level) / 100).rounded())))
        if current == target { return true }

        if baseline == nil {
            saved[request.display] = daytime
            defaults.set(saved, forKey: savedValuesKey)
        }
        guard change(to: target, display: request.display) else {
            _ = adjust(DimmingRequest(display: request.display, level: nil))
            return false
        }
        log.info("Set display backlight to \(target, privacy: .public) of \(maximum, privacy: .public)")
        return true
    }

    private func read(_ action: String, display: String) -> Int? {
        guard let value = command(display: display, arguments: [action, "luminance"]) else { return nil }
        return Int(value)
    }

    private func change(to value: Int, display: String) -> Bool {
        if read("get", display: display) == value { return true }
        guard command(display: display, arguments: ["set", "luminance", String(value)]) != nil else { return false }
        return read("get", display: display) == value
    }

    private func command(display: String, arguments: [String]) -> String? {
        guard UUID(uuidString: display) != nil,
              let url = Bundle.main.url(forAuxiliaryExecutable: "m1ddc") else { return nil }

        let output = Pipe()
        let process = Process()
        process.executableURL = url
        process.arguments = ["display", display] + arguments
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do {
            // A misbehaving display helper must not block the serial worker indefinitely.
            try process.run()
            let watchdog = DispatchWorkItem {
                if process.isRunning { process.terminate() }
            }
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 3, execute: watchdog)
            defer { watchdog.cancel() }
            let data = output.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            log.error("Cannot run the display backlight helper")
            return nil
        }
    }
}
