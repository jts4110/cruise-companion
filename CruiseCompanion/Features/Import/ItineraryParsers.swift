//
//  ItineraryParsers.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/4/26.
//

import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - Turning web pages into plain text

enum ItineraryText {
    static let monthPattern = "(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\\.?"

    static func plainText(fromHTML html: String) -> String {
        var text = html
        let removals = ["<script[\\s\\S]*?</script>", "<style[\\s\\S]*?</style>", "<!--[\\s\\S]*?-->"]
        for pattern in removals {
            text = text.replacingOccurrences(of: pattern, with: " ", options: [.regularExpression, .caseInsensitive])
        }
        text = text.replacingOccurrences(
            of: "<(?:br|/p|/div|/li|/tr|/h[1-6]|/section|/article)[^>]*>",
            with: "\n",
            options: [.regularExpression, .caseInsensitive]
        )
        text = text.replacingOccurrences(of: "</t[dh]>", with: " | ", options: [.regularExpression, .caseInsensitive])
        text = text.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        text = decodeEntities(text)
        return normalizeLines(text)
    }

    static func normalizeLines(_ text: String) -> String {
        text.components(separatedBy: .newlines)
            .map { line in
                line.replacingOccurrences(of: "[ \\t\\u{00A0}]+", with: " ", options: .regularExpression)
                    .trimmingCharacters(in: .whitespaces)
            }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    // Keeps only lines that look like itinerary lines. The on-device model has a small
    // context window, so it needs the useful part of a long page, not all of it.
    static func itinerarySection(from text: String, limit: Int = 6_500) -> String {
        let pattern = "(\\bday\\s*\\d+|\\b\(monthPattern)\\s*\\d{1,2}\\b|\\b\\d{1,2}[/.-]\\d{1,2}\\b|\\d{1,2}(:\\d{2})?\\s?[ap]\\.?m\\b|at sea|arriv|depart|itinerary)"
        let relevant = text.components(separatedBy: "\n").filter { line in
            line.count < 220 && line.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
        }
        return String(relevant.joined(separator: "\n").prefix(limit))
    }

    private static func decodeEntities(_ text: String) -> String {
        var result = text
        let named: [String: String] = [
            "&nbsp;": " ", "&amp;": "&", "&quot;": "\"", "&apos;": "'", "&lt;": "<", "&gt;": ">",
            "&ndash;": "–", "&mdash;": "—", "&middot;": "·", "&rsquo;": "’", "&lsquo;": "‘"
        ]
        for (entity, value) in named {
            result = result.replacingOccurrences(of: entity, with: value)
        }
        // Numeric entities such as &#8211;
        if let regex = try? NSRegularExpression(pattern: "&#(\\d+);") {
            let matches = regex.matches(in: result, range: NSRange(result.startIndex..., in: result)).reversed()
            for match in matches {
                guard let whole = Range(match.range, in: result),
                      let digits = Range(match.range(at: 1), in: result),
                      let code = UInt32(result[digits]),
                      let scalar = Unicode.Scalar(code) else { continue }
                result.replaceSubrange(whole, with: String(Character(scalar)))
            }
        }
        return result
    }
}

// MARK: - Itineraries embedded in a page as JSON

enum JSONItineraryFinder {
    private static let nameKeys = ["portname", "port", "portofcall", "destination", "destinationname", "location", "name", "title"]
    private static let dateKeys = ["date", "day", "calendardate", "portdate", "arrivaldate", "departuredate", "startdate"]

    static func find(in html: String) -> RawItinerary? {
        let pattern = "<script[^>]*(?:application/(?:ld\\+)?json|__NEXT_DATA__)[^>]*>([\\s\\S]*?)</script>"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(html.startIndex..., in: html)

        for match in regex.matches(in: html, range: range) {
            guard let bodyRange = Range(match.range(at: 1), in: html),
                  let data = String(html[bodyRange]).data(using: .utf8),
                  let json = try? JSONSerialization.jsonObject(with: data),
                  let found = search(json, depth: 0) else { continue }
            return found
        }
        return nil
    }

    // Walks the JSON looking for a list of three or more entries that each look like a port with a date
    private static func search(_ node: Any, depth: Int) -> RawItinerary? {
        guard depth < 12 else { return nil }

        if let array = node as? [Any] {
            let dictionaries = array.compactMap { $0 as? [String: Any] }
            if dictionaries.count >= 3 {
                let stops = dictionaries.compactMap { stop(from: $0) }
                if stops.count >= 3 {
                    return RawItinerary(shipName: nil, stops: stops)
                }
            }
            for item in array {
                if let found = search(item, depth: depth + 1) { return found }
            }
        } else if let dictionary = node as? [String: Any] {
            for value in dictionary.values {
                if let found = search(value, depth: depth + 1) { return found }
            }
        }
        return nil
    }

    private static func stop(from dictionary: [String: Any]) -> RawStop? {
        var lowered: [String: Any] = [:]
        for (key, value) in dictionary {
            lowered[key.lowercased()] = value
        }

        var name: String?
        for key in nameKeys {
            if let candidate = lowered[key] as? String, !candidate.isEmpty, candidate.count < 60 {
                name = candidate
                break
            }
        }
        guard let name, !name.lowercased().contains("at sea") else { return nil }

        var parts: (year: Int, month: Int, day: Int)?
        for key in dateKeys {
            if let text = lowered[key] as? String, let found = parseDate(text) {
                parts = found
                break
            }
        }
        if parts == nil {
            for (key, value) in lowered where key.contains("arriv") || key.contains("depart") {
                if let text = value as? String, let found = parseDate(text) {
                    parts = found
                    break
                }
            }
        }
        guard let parts else { return nil }

        var arrival: Int?
        var departure: Int?
        for (key, value) in lowered {
            guard let text = value as? String else { continue }
            if key.contains("arriv"), arrival == nil { arrival = parseTime(text) }
            if key.contains("depart"), departure == nil { departure = parseTime(text) }
        }

        return RawStop(
            name: name,
            year: parts.year,
            month: parts.month,
            day: parts.day,
            arrivalMinutes: arrival,
            departureMinutes: departure
        )
    }

    private static func parseDate(_ text: String) -> (year: Int, month: Int, day: Int)? {
        let pieces = text.prefix(10).split(separator: "-")
        guard pieces.count == 3,
              let year = Int(pieces[0]), let month = Int(pieces[1]), let day = Int(pieces[2]),
              year > 2000, (1...12).contains(month), (1...31).contains(day) else { return nil }
        return (year, month, day)
    }

    private static func parseTime(_ text: String) -> Int? {
        if let tIndex = text.firstIndex(of: "T") {
            let clock = text[text.index(after: tIndex)...].prefix(5).split(separator: ":")
            if clock.count == 2, let hour = Int(clock[0]), let minute = Int(clock[1]) {
                return hour * 60 + minute
            }
        }
        return BasicItineraryReader.times(in: text).first
    }
}

// MARK: - The basic reader (works on every device)

enum BasicItineraryReader {
    static func read(_ text: String) -> RawItinerary {
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue)
        var stops: [RawStop] = []

        for line in text.components(separatedBy: "\n") {
            let lower = line.lowercased()
            if lower.contains("at sea") || lower.contains("sea day") || lower.contains("cruising") { continue }
            guard line.count < 200, let found = dateParts(in: line, detector: detector) else { continue }

            let name = cleanName(from: line, removing: found.range)
            guard name.filter(\.isLetter).count >= 3 else { continue }

            let clockTimes = times(in: line)
            var arrival: Int?
            var departure: Int?
            if clockTimes.count >= 2 {
                arrival = clockTimes[0]
                departure = clockTimes[1]
            } else if let only = clockTimes.first {
                if lower.contains("depart") && !lower.contains("arriv") {
                    departure = only
                } else {
                    arrival = only
                }
            }

            let stop = RawStop(
                name: name,
                year: found.year,
                month: found.month,
                day: found.day,
                arrivalMinutes: arrival,
                departureMinutes: departure
            )
            if let last = stops.last, last.name == stop.name, last.day == stop.day, last.month == stop.month { continue }
            stops.append(stop)
        }
        return RawItinerary(shipName: nil, stops: stops)
    }

    // Every clock time in the text, in order, as minutes after midnight
    static func times(in text: String) -> [Int] {
        var found: [(position: Int, minutes: Int)] = []
        let nsText = text as NSString
        let full = NSRange(location: 0, length: nsText.length)

        // 8:30 AM, 5pm, 5 p.m.
        if let regex = try? NSRegularExpression(pattern: "(\\d{1,2})(?::(\\d{2}))?\\s*([ap])\\.?m\\b", options: [.caseInsensitive]) {
            for match in regex.matches(in: text, range: full) {
                var hour = Int(nsText.substring(with: match.range(at: 1))) ?? 0
                var minute = 0
                if match.range(at: 2).location != NSNotFound {
                    minute = Int(nsText.substring(with: match.range(at: 2))) ?? 0
                }
                let isPM = nsText.substring(with: match.range(at: 3)).lowercased() == "p"
                if hour == 12 { hour = 0 }
                if isPM { hour += 12 }
                found.append((match.range.location, hour * 60 + minute))
            }
        }

        // 17:30
        if let regex = try? NSRegularExpression(pattern: "\\b([01]?\\d|2[0-3]):([0-5]\\d)\\b(?!\\s*[ap]\\.?m)") {
            for match in regex.matches(in: text, range: full) {
                let hour = Int(nsText.substring(with: match.range(at: 1))) ?? 0
                let minute = Int(nsText.substring(with: match.range(at: 2))) ?? 0
                found.append((match.range.location, hour * 60 + minute))
            }
        }

        return found.sorted { $0.position < $1.position }.map(\.minutes)
    }

    private static func dateParts(
        in line: String,
        detector: NSDataDetector?
    ) -> (year: Int, month: Int, day: Int, range: Range<String.Index>)? {
        guard let detector else { return nil }
        let nsRange = NSRange(line.startIndex..., in: line)
        let dayPattern = "(\(ItineraryText.monthPattern))\\s*\\d{1,2}|\\d{1,2}\\s*(\(ItineraryText.monthPattern))|\\d{1,2}[/.-]\\d{1,2}"

        for match in detector.matches(in: line, options: [], range: nsRange) {
            guard let date = match.date, let range = Range(match.range, in: line) else { continue }
            let text = String(line[range])
            // The detector also reports clock times as dates, so keep only matches that name a day
            guard text.range(of: dayPattern, options: [.regularExpression, .caseInsensitive]) != nil else { continue }

            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = match.timeZone ?? .current
            let components = calendar.dateComponents([.year, .month, .day], from: date)
            guard var year = components.year, let month = components.month, let day = components.day else { continue }

            // Pages often leave the year off. If the date landed well in the past, use the next year.
            if text.range(of: "\\b20\\d{2}\\b", options: .regularExpression) == nil,
               date < Date().addingTimeInterval(-30 * 86_400) {
                year += 1
            }
            return (year, month, day, range)
        }
        return nil
    }

    private static func cleanName(from line: String, removing dateRange: Range<String.Index>) -> String {
        var name = line
        name.removeSubrange(dateRange)

        let removals = [
            "(\\d{1,2})(?::\\d{2})?\\s*[ap]\\.?m\\b",
            "\\b([01]?\\d|2[0-3]):[0-5]\\d\\b",
            "\\bday\\s*\\d+\\b",
            "\\b(?:arrives?|arrival|arriving|departs?|departure|departing|all aboard|docks?)\\b",
            "\\b(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday)\\b",
            "\\b(?:mon|tue|tues|wed|thu|thur|thurs|fri|sat|sun)\\b[,.]?"
        ]
        for pattern in removals {
            name = name.replacingOccurrences(of: pattern, with: " ", options: [.regularExpression, .caseInsensitive])
        }
        name = name.replacingOccurrences(of: "[|–—•·:;()\\[\\]]", with: " - ", options: .regularExpression)

        let segments = name.components(separatedBy: " - ")
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " ,-–—.")) }
            .filter { $0.filter(\.isLetter).count >= 3 }
        return segments.first ?? ""
    }
}

// MARK: - Apple Intelligence reader (iPhones that support it)

#if canImport(FoundationModels)
@Generable
struct ExtractedItinerary {
    @Guide(description: "The ship's name, or an empty string if the text does not say")
    var shipName: String

    @Guide(description: "Every port of call in order. Skip days at sea.", .maximumCount(25))
    var stops: [ExtractedStop]
}

@Generable
struct ExtractedStop {
    @Guide(description: "Port or city name, for example Cozumel, Mexico")
    var name: String

    @Guide(description: "Calendar date as YYYY-MM-DD, or an empty string if unknown")
    var date: String

    @Guide(description: "Arrival time as HH:mm in 24-hour time, or an empty string if not stated")
    var arrival: String

    @Guide(description: "Departure time as HH:mm in 24-hour time, or an empty string if not stated")
    var departure: String
}
#endif

enum SmartItineraryReader {
    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if case .available = SystemLanguageModel.default.availability { return true }
        #endif
        return false
    }

    static func read(_ text: String) async throws -> RawItinerary {
        #if canImport(FoundationModels)
        let session = LanguageModelSession(
            instructions: "You extract cruise itineraries from messy text. Only use information in the text. Never invent ports."
        )
        let today = Date().formatted(.iso8601.year().month().day().dateSeparator(.dash))
        let prompt = """
        Today is \(today). Extract the ship name and every port of call, in order, from this cruise itinerary text. \
        Skip days at sea. Give each date as YYYY-MM-DD, and if the year is missing use the next occurrence of that date. \
        Give times in 24-hour HH:mm, or leave them empty if the text has none.

        \(text)
        """
        let response = try await session.respond(to: prompt, generating: ExtractedItinerary.self)
        return map(response.content)
        #else
        throw ItineraryImportError.nothingFound
        #endif
    }

    #if canImport(FoundationModels)
    private static func map(_ extracted: ExtractedItinerary) -> RawItinerary {
        let stops: [RawStop] = extracted.stops.compactMap { stop in
            let pieces = stop.date.split(separator: "-")
            guard !stop.name.isEmpty, pieces.count == 3,
                  let year = Int(pieces[0]), let month = Int(pieces[1]), let day = Int(pieces[2]) else { return nil }
            return RawStop(
                name: stop.name,
                year: year,
                month: month,
                day: day,
                arrivalMinutes: minutes(from: stop.arrival),
                departureMinutes: minutes(from: stop.departure)
            )
        }
        let ship = extracted.shipName.trimmingCharacters(in: .whitespaces)
        return RawItinerary(shipName: ship.isEmpty ? nil : ship, stops: stops)
    }

    private static func minutes(from clock: String) -> Int? {
        let pieces = clock.split(separator: ":")
        guard pieces.count == 2, let hour = Int(pieces[0]), let minute = Int(pieces[1]) else { return nil }
        return hour * 60 + minute
    }
    #endif
}
