import Foundation

/// English scheduling syntax shared by model output and the offline fallback.
enum ScheduleParser {
    nonisolated private static let weekdays = [
        "sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"
    ]
    nonisolated private static let months = [
        "jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"
    ]
    nonisolated private static let shortDay = #"(?:sun|mon|tue|wed|thu|fri|sat)"#
    // Short weekday labels overlap English nouns and verbs. A calendar heading,
    // an explicit day qualifier, a clock, or a terminal date slot gives them scope.
    nonisolated private static let dayPattern =
        #"\b(?:(?:this|next|last)\s+)?(?:sunday|monday|tuesday|wednesday|thursday|friday|saturday)\b"#
        + #"|\b(?:day after tomorrow|today|tomorrow|tonight|yesterday)\b"#
        + #"|\b(?:this|next|last)\s+"# + shortDay + #"\b"#
        + #"|(?:(?<=\bon\s)|(?<=\bby\s)|(?<=\bbefore\s)|(?<=\buntil\s))"# + shortDay + #"\b"#
        + #"|(?<!\bthe\s)(?<!\ba\s)(?<!\ban\s)(?<!\bmy\s)(?<!\byour\s)\b"# + shortDay
        + #"\b(?=[.]?(?:\s*[,;!?]?\s*$|,?\s+(?:at\b|noon\b|midnight\b|\d{1,2}(?::|\s*[ap]m))))"#
    nonisolated private static let monthPattern = #"(?:jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)"#
    nonisolated private static let absolutePattern =
        #"\b(\d{4})-(\d{2})-(\d{2})(?=\b|t\d)|\b("# + monthPattern
        + #")\s+(\d{1,2})(?:st|nd|rd|th)?(?:,?\s+(\d{4}))?\b|\b(\d{1,2})(?:st|nd|rd|th)?\s+("#
        + monthPattern + #")(?:,?\s+(\d{4}))?\b"#
    nonisolated private static let numericDate = #"(?<![\w/])(\d{1,2})/(\d{1,2})(?:/(\d{4}))?(?![\w/])"#
    nonisolated private static let clock = #"(?:noon|midnight|\d{1,2}(?::\d{2})?(?:\s*[ap]m)?)"#
    nonisolated private static let clockRange = #"\b("# + clock + #")\s*(?:-|–|—|\bto\b)\s*("# + clock + #")(?![\w:])"#
    nonisolated private static let clockToken = #"(?<![\w:/+\-])(?:around\s+|about\s+|at\s+|@\s*|~\s*|(?<=t))?("#
        + clock + #")(?![\w:/]|[.]\d)"#
    nonisolated private static let timeZonePattern = #"\b(utc|gmt)([+-]\d{1,2}(?::?\d{2})?)?(?![\w:+-])|(?<=\d)(z|[+-]\d{2}:?\d{2})\b"#
    nonisolated private static let numberWords = [
        "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"
    ]
    nonisolated private static let quantity = #"(\d{1,4}(?:\.\d{1,2})?|a|an|"#
        + numberWords.joined(separator: "|") + ")"
    nonisolated private static let durationPattern = #"\b(for|in)\s+(?:(about|around)\s+)?"# + quantity
        + #"\s*(hours?|hrs?|minutes?|mins?)\b(?:\s*(?:and\s+)?"# + quantity
        + #"\s*(?:minutes?|mins?)\b)?"#
    nonisolated private static let openTimePattern =
        #"\b(?:after|before)\s+(?:breakfast|lunch|dinner|work|noon|midnight|\d{1,2}(?::\d{2}(?:\s*[ap]m)?|\s*[ap]m))\b"#
    nonisolated private static let unresolvedPattern = #"\b(?:(?:next|this|last)\s+(?:week|month|year|weekend)|every\s+(?:day|week|month|year|monday|tuesday|wednesday|thursday|friday|saturday|sunday)|(?:early|late)\s+(?:morning|afternoon|evening)|(?:morning|afternoon|evening|eod|end of day|weekend))\b|\b\d{1,2}/\d{1,2}(?:[/.]\d{2,4})?\b"#

    nonisolated static func mentionsDay(_ text: String) -> Bool {
        let lower = text.lowercased()
        return !matches(dayPattern, in: lower).isEmpty || !matches(absolutePattern, in: lower).isEmpty
            || !matches(numericDate, in: lower).isEmpty
    }

    /// True when nothing but dates, times and their connecting words remain: "tomorrow at 6 PM", not "Sunday Market".
    nonisolated static func isOnlySchedule(_ text: String) -> Bool {
        var rest = text.lowercased().replacingOccurrences(of: #"\b([ap])\.\s*m\b\.?"#, with: "$1m", options: .regularExpression)
        for pattern in [absolutePattern, numericDate, durationPattern, openTimePattern, unresolvedPattern, dayPattern,
                        #"\b"# + clock + #"\b"#, #"\b(?:at|on|in|by|from|to|until|around|about|the)\b"#] {
            rest = rest.replacingOccurrences(of: pattern, with: " ", options: .regularExpression)
        }
        return rest.rangeOfCharacter(from: .alphanumerics) == nil
    }

    nonisolated static func resolve(
        _ expressions: [String],
        kind: IntentKind,
        referenceDate: Date,
        calendar localCalendar: Calendar
    ) -> ActionDateTime? {
        guard !expressions.isEmpty else { return nil }
        let inputs = expressions.map {
            $0.lowercased().replacingOccurrences(
                of: #"(?<![a-z])([ap])\.\s*m\.?"#, with: "$1m", options: .regularExpression
            )
        }
        let joined = inputs.joined(separator: "\n")
        let raw = expressions.reversed().joined(separator: " ")

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = localCalendar.timeZone
        let zones = matches(timeZonePattern, in: joined)
        let offsets = Set(zones.compactMap { offset($0[2] ?? $0[3] ?? "z") })
        let explicitZone = offsets.first.flatMap(TimeZone.init(secondsFromGMT:))
        if let explicitZone { calendar.timeZone = explicitZone }
        let today = calendar.startOfDay(for: referenceDate)

        var absoluteDays: Set<Date> = []
        var relativeDays: Set<Date> = []
        var weekdaysFound: Set<Int> = []
        var invalidDate = false
        var clockInputs: [String] = []
        for input in inputs {
            let absolute = matches(absolutePattern, in: input)
            for match in absolute {
                guard let date = absoluteDay(match, today: today, calendar: calendar) else {
                    invalidDate = true
                    continue
                }
                absoluteDays.insert(date)
            }
            for match in matches(numericDate, in: input) {
                guard let first = match[1].flatMap(Int.init), let second = match[2].flatMap(Int.init),
                      first == second || first > 12 || second > 12,
                      let date = absoluteDay(
                        month: min(first, second), day: max(first, second), year: match[3].flatMap(Int.init),
                        today: today, calendar: calendar
                      ) else {
                    invalidDate = true
                    continue
                }
                absoluteDays.insert(date)
            }
            // If a written calendar slot contains a damaged ISO date, the nearby
            // clock must not take the ordinary time-only path and resolve to today.
            let withoutAbsoluteDates = input.replacingOccurrences(of: absolutePattern, with: " ", options: .regularExpression)
            if withoutAbsoluteDates.range(
                of: #"\bon\s+\d{4}-[a-z\d]{1,2}-[a-z\d]{1,2}\b"#, options: .regularExpression
            ) != nil { invalidDate = true }
            let relative = matches(dayPattern, in: input)
            for match in relative {
                if let weekday = weekdayNumber(match[0] ?? "") { weekdaysFound.insert(weekday) }
                if let date = relativeDay(match[0] ?? "", today: today, calendar: calendar) {
                    relativeDays.insert(date)
                }
            }
            let withoutDates = withoutAbsoluteDates
                .replacingOccurrences(of: #"(?<=\s)t(?=\d{2}:)"#, with: "", options: .regularExpression)
                .replacingOccurrences(of: dayPattern, with: " ", options: .regularExpression)
                .replacingOccurrences(of: unresolvedPattern, with: " ", options: .regularExpression)
                .replacingOccurrences(of: timeZonePattern, with: " ", options: .regularExpression)
            clockInputs.append(withoutDates)
        }

        let detectedDays = absoluteDays.union(relativeDays)
        // An explicit date can also be written with its weekday, e.g. Tuesday, December 8.
        let days = absoluteDays.count == 1 && weekdaysFound.count == 1
            && weekdaysFound.first == absoluteDays.first.map({ calendar.component(.weekday, from: $0) })
            ? absoluteDays.union(Set(inputs.flatMap { matches(dayPattern, in: $0) }
                .compactMap { match in
                    guard let value = match[0], weekdayNumber(value) == nil else { return nil }
                    return relativeDay(value, today: today, calendar: calendar)
                }))
            : detectedDays

        let durations = matches(durationPattern, in: joined)
        let offsetsFromNow = Set(durations.filter { $0[1] == "in" }.compactMap(durationSeconds))
        let lengths = Set(durations.filter { $0[1] == "for" }.compactMap(durationSeconds))
        let durationIsApproximate = durations.contains { $0[2] != nil }
        let explicitlyAllDay = joined.range(of: #"\ball[ -]day\b"#, options: .regularExpression) != nil
        let unsupportedZone = joined.range(
            of: #"(?i)\b\d{1,2}(?::\d{2})?\s*(?:[ap]m\s+|\s+)(?:ist|pt|et|ct|mt|pst|pdt|est|edt|cst|cdt|mst|mdt|cet|cest|bst|jst|aest)\b"#,
            options: .regularExpression
        ) != nil

        let morningHint = joined.range(of: #"\b(?:in the|today|tomorrow|[a-z]+day) morning\b"#,
                                       options: .regularExpression) != nil
        let eveningHint = joined.range(of: #"\b(?:tonight|(?:in the|today|tomorrow|[a-z]+day) (?:afternoon|evening))\b"#,
                                       options: .regularExpression) != nil

        var startClocks: Set<Clock> = []
        var endClocks: Set<Clock> = []
        var invalidClock = false
        for (index, input) in clockInputs.enumerated() {
            let ranges = matches(clockRange, in: input)
            for range in ranges {
                guard let first = range[1], let second = range[2],
                      // A range must contain a clock marker or appear after "from".
                      first.contains(":") || second.contains(":") || meridiem(first) != nil
                        || meridiem(second) != nil || input.contains("from ") else { continue }
                guard let pair = clockPair(first, second) else {
                    invalidClock = true
                    continue
                }
                startClocks.insert(pair.0)
                endClocks.insert(pair.1)
            }
            let withoutRanges = input.replacingOccurrences(of: clockRange, with: " ", options: .regularExpression)
            for match in matches(clockToken, in: withoutRanges) {
                guard let full = match[0], let token = match[1] else { continue }
                let anchored = full != token || token.contains(":") || meridiem(token) != nil
                    || token == "noon" || token == "midnight"
                guard anchored else { continue }
                if let value = parseClock(token, approximate: full.hasPrefix("around") || full.hasPrefix("about")
                    || full.hasPrefix("~"), periodHint: morningHint ? "am" : (eveningHint ? "pm" : nil)) {
                    startClocks.insert(value)
                } else {
                    invalidClock = true
                }
            }
            if input.range(of: #"\b(?:at|around|about)\s+\d{3,}\b|\b\d{1,2}:(?:\d\b|\d{3,}|\d{2}:\d)"#,
                           options: .regularExpression) != nil && index == 0 {
                invalidClock = true
            }
        }

        let unsupportedWording = joined.replacingOccurrences(of: numericDate, with: " ", options: .regularExpression)
        let unresolved = !matches(unresolvedPattern, in: unsupportedWording).isEmpty
        let openTime = !matches(openTimePattern, in: joined).isEmpty
        let hasTiming = !days.isEmpty || !startClocks.isEmpty || invalidDate || invalidClock
            || unresolved || openTime || explicitlyAllDay || !durations.isEmpty || !zones.isEmpty
        guard hasTiming else { return nil }

        let pending = ActionDateTime(rawExpression: raw, ambiguous: true)
        let alternativeClock = clock + #"\s+or\s+(?:at\s+)?"# + clock + #"\b"#
        let hasAlternativeClock = inputs[0].range(of: alternativeClock, options: .regularExpression) != nil
        guard !invalidDate, !invalidClock, !unsupportedZone, !openTime, zones.isEmpty || !offsets.isEmpty,
              durations.allSatisfy({ durationSeconds($0) != nil }),
              offsets.count <= 1, days.count <= 1,
              startClocks.count <= 1, endClocks.count <= 1, lengths.count <= 1, offsetsFromNow.count <= 1,
              !hasAlternativeClock else { return pending }
        if let offsetFromNow = offsetsFromNow.first {
            guard days.isEmpty, startClocks.isEmpty, offsetFromNow > 0 else { return pending }
            let start = referenceDate.addingTimeInterval(offsetFromNow)
            return ActionDateTime(rawExpression: raw, startDate: start,
                                  endDate: kind == .meeting ? lengths.first.map(start.addingTimeInterval) : nil,
                                  ambiguous: durationIsApproximate)
        }

        guard let startClock = startClocks.first else {
            guard !unresolved, let day = days.first, kind != .meeting || explicitlyAllDay else {
                return ActionDateTime(rawExpression: raw, ambiguous: unresolved || days.isEmpty)
            }
            var floatingCalendar = calendar
            floatingCalendar.timeZone = localCalendar.timeZone
            let dayComponents = calendar.dateComponents([.year, .month, .day], from: day)
            guard let floatingDay = floatingCalendar.date(from: dayComponents) else { return pending }
            return ActionDateTime(rawExpression: raw, startDate: floatingDay, allDay: true,
                                  ambiguous: floatingDay < floatingCalendar.startOfDay(for: referenceDate))
        }
        guard !explicitlyAllDay, !(morningHint && eveningHint),
              !unresolved || !days.isEmpty && (morningHint || eveningHint) else { return pending }
        let day = days.first ?? today
        guard let start = clockDate(startClock, on: day, calendar: calendar) else { return pending }
        // A time without a date may be proposed today if still upcoming. Never silently roll it forward.
        guard !days.isEmpty || start >= referenceDate else { return pending }

        var end: Date?
        if let endClock = endClocks.first {
            guard kind == .meeting,
                  let resolvedEnd = clockDate(endClock, on: day, calendar: calendar),
                  resolvedEnd > start else { return pending }
            if let length = lengths.first, resolvedEnd.timeIntervalSince(start) != length { return pending }
            end = resolvedEnd
        } else if let length = lengths.first, kind == .meeting {
            guard length > 0 else { return pending }
            end = start.addingTimeInterval(length)
        }
        return ActionDateTime(
            rawExpression: raw,
            startDate: start,
            endDate: end,
            ambiguous: startClock.ambiguous || endClocks.first?.ambiguous == true
                || durationIsApproximate || days.isEmpty || start < referenceDate
        )
    }

    nonisolated private static func matches(_ pattern: String, in text: String) -> [[String?]] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { match in
            (0..<match.numberOfRanges).map { index in
                Range(match.range(at: index), in: text).map { String(text[$0]) }
            }
        }
    }

    nonisolated private static func weekdayNumber(_ text: String) -> Int? {
        guard let word = text.split(separator: " ").last else { return nil }
        return weekdays.firstIndex { $0.hasPrefix(word) }.map { $0 + 1 }
    }

    nonisolated private static func relativeDay(_ text: String, today: Date, calendar: Calendar) -> Date? {
        let delta: Int
        switch text {
        case "today", "tonight": delta = 0
        case "tomorrow": delta = 1
        case "day after tomorrow": delta = 2
        case "yesterday": delta = -1
        default:
            guard let weekday = weekdayNumber(text) else { return nil }
            let daysUntil = (weekday - calendar.component(.weekday, from: today) + 7) % 7
            if text.hasPrefix("last ") {
                delta = daysUntil - 7
            } else {
                delta = text.hasPrefix("next ") && daysUntil == 0 ? 7 : daysUntil
            }
        }
        return calendar.date(byAdding: .day, value: delta, to: today)
    }

    nonisolated private static func absoluteDay(_ match: [String?], today: Date, calendar: Calendar) -> Date? {
        let year = (match[1] ?? match[6] ?? match[9]).flatMap(Int.init)
        let month = match[2].flatMap(Int.init) ?? (match[4] ?? match[8]).flatMap { word in
            months.firstIndex(of: String(word.prefix(3))).map { $0 + 1 }
        }
        guard let month, let day = (match[3] ?? match[5] ?? match[7]).flatMap(Int.init) else { return nil }
        return absoluteDay(month: month, day: day, year: year, today: today, calendar: calendar)
    }

    nonisolated private static func absoluteDay(
        month: Int, day: Int, year: Int?, today: Date, calendar: Calendar
    ) -> Date? {
        let currentYear = calendar.component(.year, from: today)
        func date(in year: Int) -> Date? {
            guard (1...9999).contains(year) else { return nil }
            let components = DateComponents(year: year, month: month, day: day)
            guard let date = calendar.date(from: components),
                  calendar.dateComponents([.year, .month, .day], from: date) == components else { return nil }
            return date
        }
        guard let result = date(in: year ?? currentYear) else { return nil }
        return year == nil && result < today ? date(in: currentYear + 1) : result
    }

    nonisolated private static func offset(_ value: String) -> Int? {
        if value == "z" { return 0 }
        let digits = value.dropFirst().replacingOccurrences(of: ":", with: "")
        let hours = digits.count > 2 ? Int(digits.dropLast(2)) : Int(digits)
        let minutes = digits.count > 2 ? Int(digits.suffix(2)) : 0
        guard let hours, let minutes, hours <= 14, minutes < 60 else { return nil }
        return (hours * 3600 + minutes * 60) * (value.hasPrefix("-") ? -1 : 1)
    }

    nonisolated private static func durationSeconds(_ match: [String?]) -> TimeInterval? {
        guard let amount = match[3].flatMap(durationQuantity), amount > 0 else { return nil }
        let hours = match[4]?.hasPrefix("h") == true
        guard hours || match[5] == nil else { return nil }
        let extraMinutes = match[5].flatMap(durationQuantity) ?? 0
        return amount * (hours ? 3600 : 60) + extraMinutes * 60
    }

    nonisolated private static func durationQuantity(_ word: String) -> Double? {
        if word == "a" || word == "an" { return 1 }
        return Double(word) ?? numberWords.firstIndex(of: word).map { Double($0 + 1) }
    }

    nonisolated private struct Clock: Hashable, Sendable {
        let hour: Int
        let minute: Int
        let ambiguous: Bool
    }

    nonisolated private static func meridiem(_ token: String) -> String? {
        token.hasSuffix("am") ? "am" : token.hasSuffix("pm") ? "pm" : nil
    }

    nonisolated private static func parseClock(
        _ token: String,
        approximate: Bool = false,
        periodHint: String? = nil
    ) -> Clock? {
        if token == "noon" { return Clock(hour: 12, minute: 0, ambiguous: approximate) }
        if token == "midnight" { return Clock(hour: 0, minute: 0, ambiguous: approximate) }
        let period = meridiem(token)
        let number = period == nil ? token : String(token.dropLast(2))
        let parts = number.trimmingCharacters(in: .whitespaces).split(separator: ":")
        guard let first = parts.first, let hour = Int(first), hour < 24,
              let minute = parts.count == 2 ? Int(parts[1]) : 0, minute < 60 else { return nil }
        if let period {
            guard (1...12).contains(hour), periodHint == nil || periodHint == period else { return nil }
            return Clock(hour: hour % 12 + (period == "pm" ? 12 : 0), minute: minute, ambiguous: approximate)
        }
        let missingMeridiem = (1...12).contains(hour) && !first.hasPrefix("0")
        let normalizedHour = missingMeridiem ? hour % 12 + (periodHint == "am" ? 0 : 12) : hour
        return Clock(
            hour: normalizedHour,
            minute: minute,
            ambiguous: approximate || (missingMeridiem && periodHint == nil)
        )
    }

    nonisolated private static func clockPair(_ first: String, _ second: String) -> (Clock, Clock)? {
        let firstPeriod = meridiem(first)
        let secondPeriod = meridiem(second)
        let start = parseClock(firstPeriod == nil && first != "noon" && first != "midnight"
                               ? first + (secondPeriod ?? "") : first)
        let end = parseClock(secondPeriod == nil && second != "noon" && second != "midnight"
                             ? second + (firstPeriod ?? "") : second)
        guard let start, let end else { return nil }
        return (start, end)
    }

    nonisolated private static func clockDate(_ clock: Clock, on day: Date, calendar: Calendar) -> Date? {
        var components = calendar.dateComponents([.year, .month, .day], from: day)
        components.hour = clock.hour
        components.minute = clock.minute
        components.second = 0
        guard let date = calendar.date(from: components),
              calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date) == components else {
            return nil
        }
        // A fall-back transition can contain two instances of the same local clock time.
        let first = calendar.nextDate(after: day.addingTimeInterval(-1), matching: components,
                                      matchingPolicy: .strict, repeatedTimePolicy: .first)
        let last = calendar.nextDate(after: day.addingTimeInterval(-1), matching: components,
                                     matchingPolicy: .strict, repeatedTimePolicy: .last)
        return first == last ? date : nil
    }
}
