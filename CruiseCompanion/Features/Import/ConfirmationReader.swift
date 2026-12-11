//
//  ConfirmationReader.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/9/26.
//

import Foundation

// Reads the standard confirmation a cruise line or travel agent sends: the ship, the sailing dates,
// the port table, the boarding rule, and the "Included" list of packages and credits.
enum ConfirmationReader {

    // MARK: - Patterns

    private static let day = "(?:mon|tue|wed|thu|fri|sat|sun)[a-z]*\\.?"
    private static let date = "(\\d{1,2})-([a-z]{3})[a-z]*"
    private static let time = "(\\d{1,2}):(\\d{2})\\s*([ap])\\.?m\\.?"
    private static let guests = "(?:\\s+\\d+(?:;\\d+)*)?"

    // Tue 20-Jan 7:00 am Tue 20-Jan 4:00 pm Dock PUERTO PLATA, DOMINICAN REPUBLIC 1;2;3
    private static let portPattern =
        "^\(day)\\s+\(date)\\s+\(time)\\s+\(day)\\s+\(date)\\s+\(time)\\s+(?:(dock|tender)\\s+)?(.+?)\(guests)$"
    // Sun 18-Jan 5:30 pm SHIP DEPARTS MIAMI, FLORIDA, US 1;2;3
    private static let embarkPattern =
        "^\(day)\\s+\(date)\\s+\(time)\\s+ship\\s+departs\\s+(.+?)\(guests)$"
    // Sun 25-Jan 7:00 am SHIP ARRIVES AT MIAMI, FLORIDA, US 1;2;3
    private static let arrivePattern =
        "^\(day)\\s+\(date)\\s+\(time)\\s+ship\\s+arrives\\s+(?:at\\s+)?(.+?)\(guests)$"

    // MARK: - The whole document

    // Returns nil when the text does not look like a confirmation with a port table
    static func read(_ text: String) -> RawItinerary? {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        let sailing = sailingDates(in: text)
        var stops: [RawStop] = []
        var disembarkDay: RawDay?

        for line in lines {
            if let g = match(portPattern, in: line) {
                guard let arrivalMonth = monthNumber(g[2]), let departureMonth = monthNumber(g[7]),
                      let arrivalDay = Int(g[1]), let departureDay = Int(g[6]) else { continue }

                let arrival = RawDay(
                    year: year(forMonth: arrivalMonth, day: arrivalDay, sailing: sailing),
                    month: arrivalMonth,
                    day: arrivalDay
                )
                let departure = RawDay(
                    year: year(forMonth: departureMonth, day: departureDay, sailing: sailing),
                    month: departureMonth,
                    day: departureDay
                )
                stops.append(RawStop(
                    name: titleCase(g[12]),
                    year: arrival.year,
                    month: arrival.month,
                    day: arrival.day,
                    arrivalMinutes: clock(g[3], g[4], g[5]),
                    departureMinutes: clock(g[8], g[9], g[10]),
                    departureDayOffset: dayOffset(from: arrival, to: departure),
                    isEmbarkation: false,
                    isTender: g[11].lowercased() == "tender"
                ))
            } else if let g = match(embarkPattern, in: line) {
                guard let month = monthNumber(g[2]), let dayNumber = Int(g[1]) else { continue }
                stops.append(RawStop(
                    name: titleCase(g[6]),
                    year: year(forMonth: month, day: dayNumber, sailing: sailing),
                    month: month,
                    day: dayNumber,
                    arrivalMinutes: nil,
                    departureMinutes: clock(g[3], g[4], g[5]),
                    departureDayOffset: 0,
                    isEmbarkation: true,
                    isTender: false
                ))
            } else if let g = match(arrivePattern, in: line) {
                if let month = monthNumber(g[2]), let dayNumber = Int(g[1]) {
                    disembarkDay = RawDay(
                        year: year(forMonth: month, day: dayNumber, sailing: sailing),
                        month: month,
                        day: dayNumber
                    )
                }
            }
            // Days at sea and everything else are skipped
        }

        guard stops.count >= 2 else { return nil }

        return RawItinerary(
            shipName: shipName(in: text),
            stops: stops,
            tripTitle: itineraryTitle(in: text),
            sailingStart: sailing?.start,
            sailingEnd: sailing?.end ?? disembarkDay,
            boardingLeadMinutes: boardingLeadMinutes(in: text),
            perks: perks(in: text)
        )
    }

    // MARK: - The "Included" list

    // Reads the lines under the INCLUDED heading, such as "2 x More at Sea Specialty Dining: 3 Meals"
    static func perks(in text: String) -> [IncludedPerk] {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }

        guard let start = lines.firstIndex(where: {
            $0.range(of: "^included\\s*:?$", options: [.regularExpression, .caseInsensitive]) != nil
        }) else { return [] }

        var result: [IncludedPerk] = []
        for line in lines[(start + 1)...] {
            if line.isEmpty { continue }
            guard let g = match("^(\\d+)\\s*[x×]\\s+(.+)$", in: line),
                  let quantity = Int(g[1]), quantity > 0 else { break }

            let cleaned = g[2]
                .replacingOccurrences(of: "[™®©]", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces)

            let pieces = cleaned.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            let title = String(pieces.first ?? "").trimmingCharacters(in: .whitespaces)
            var detail: String?
            if pieces.count > 1 {
                let text = String(pieces[1]).trimmingCharacters(in: .whitespaces)
                detail = text.isEmpty ? nil : text
            }
            guard !title.isEmpty else { continue }
            result.append(IncludedPerk(title: title, detail: detail, quantity: quantity))
        }
        return result
    }

    // MARK: - Pieces of the header

    private static func shipName(in text: String) -> String? {
        guard let g = match("SHIP:\\s*(.+?)\\s+(?:SAILING|CATEGORY):", in: text) else { return nil }
        let name = titleCase(g[1])
        return name.isEmpty ? nil : name
    }

    // "7-DAY CARIBBEAN ROUND-TRIP MIAMI: BAHAMAS & DOMINICAN REPUBLIC" becomes "7-Day Caribbean Round-Trip Miami"
    private static func itineraryTitle(in text: String) -> String? {
        for line in text.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard let g = match("^ITINERARY:\\s*(.+)$", in: trimmed) else { continue }
            let beforeColon = g[1].split(separator: ":").first.map(String.init) ?? g[1]
            let title = titleCase(beforeColon)
            return title.isEmpty ? nil : title
        }
        return nil
    }

    private static func sailingDates(in text: String) -> (start: RawDay, end: RawDay)? {
        let pattern = "SAILING:\\s*(\\d{1,2})-([a-z]{3})[a-z]*-(\\d{4})\\s+to\\s+(\\d{1,2})-([a-z]{3})[a-z]*-(\\d{4})"
        guard let g = match(pattern, in: text),
              let startDay = Int(g[1]), let startMonth = monthNumber(g[2]), let startYear = Int(g[3]),
              let endDay = Int(g[4]), let endMonth = monthNumber(g[5]), let endYear = Int(g[6]) else { return nil }
        return (
            RawDay(year: startYear, month: startMonth, day: startDay),
            RawDay(year: endYear, month: endMonth, day: endDay)
        )
    }

    // "must be onboard the ship no later than two (2) hours prior to the departure time"
    private static func boardingLeadMinutes(in text: String) -> Int? {
        let pattern = "no later than\\s+(?:[a-z]+\\s*)?\\(?(\\d+)\\)?\\s*(hours?|hrs?|minutes?|mins?)\\s+(?:prior|before)"
        guard let g = match(pattern, in: text), let amount = Int(g[1]), amount > 0 else { return nil }
        return g[2].lowercased().hasPrefix("h") ? amount * 60 : amount
    }

    // MARK: - Helpers

    // The text of every group in the first match, or nil. Index 0 is the whole match.
    private static func match(_ pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let result = regex.firstMatch(in: text, range: range) else { return nil }
        return (0..<result.numberOfRanges).map { index in
            let groupRange = result.range(at: index)
            guard groupRange.location != NSNotFound, let swiftRange = Range(groupRange, in: text) else { return "" }
            return String(text[swiftRange])
        }
    }

    private static func monthNumber(_ text: String) -> Int? {
        let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
        guard let index = months.firstIndex(of: String(text.lowercased().prefix(3))) else { return nil }
        return index + 1
    }

    private static func clock(_ hour: String, _ minute: String, _ meridiem: String) -> Int? {
        guard let h = Int(hour), let m = Int(minute) else { return nil }
        var hour24 = h % 12
        if meridiem.lowercased().hasPrefix("p") { hour24 += 12 }
        return hour24 * 60 + m
    }

    // The itinerary leaves the year off each date, so it comes from the sailing dates. A trip that
    // crosses New Year's has its January dates in the following year.
    private static func year(forMonth month: Int, day: Int, sailing: (start: RawDay, end: RawDay)?) -> Int {
        if let sailing {
            return sailing.start.year + (month < sailing.start.month ? 1 : 0)
        }
        let calendar = Calendar.current
        let thisYear = calendar.component(.year, from: Date())
        if let date = calendar.date(from: DateComponents(year: thisYear, month: month, day: day)),
           date < Date().addingTimeInterval(-30 * 86_400) {
            return thisYear + 1
        }
        return thisYear
    }

    private static func dayOffset(from first: RawDay, to second: RawDay) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        guard let a = calendar.date(from: DateComponents(year: first.year, month: first.month, day: first.day)),
              let b = calendar.date(from: DateComponents(year: second.year, month: second.month, day: second.day)) else {
            return 0
        }
        return max(0, calendar.dateComponents([.day], from: a, to: b).day ?? 0)
    }

    // Confirmations print names in capitals. "PUERTO PLATA, DOMINICAN REPUBLIC" becomes
    // "Puerto Plata, Dominican Republic", and short pieces such as "US" stay as they are.
    private static func titleCase(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard trimmed == trimmed.uppercased() else { return trimmed }   // already mixed case, keep it
        return trimmed
            .components(separatedBy: ",")
            .map { part in
                let piece = part.trimmingCharacters(in: .whitespaces)
                return piece.filter(\.isLetter).count <= 3 ? piece : piece.capitalized
            }
            .joined(separator: ", ")
    }
}
