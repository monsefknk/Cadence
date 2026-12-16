import Foundation

public struct CronError: Error, Equatable, CustomStringConvertible {
    public var message: String
    public var description: String { message }
}

/// A parsed five-field cron expression: minute hour day-of-month month day-of-week.
public struct Cron: Equatable, Sendable {
    public struct Field: Equatable, Sendable {
        public let name: String
        public let range: ClosedRange<Int>
        public var values: Set<Int>
        /// True when written as `*` (or an equivalent full range), which matters for day matching.
        public var isWildcard: Bool
        public var source: String
    }

    public var minute: Field, hour: Field, dayOfMonth: Field, month: Field, dayOfWeek: Field
    public var expression: String

    static let monthNames = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
    static let dayNames = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]
    static let macros = ["@yearly": "0 0 1 1 *", "@annually": "0 0 1 1 *", "@monthly": "0 0 1 * *",
                         "@weekly": "0 0 * * 0", "@daily": "0 0 * * *", "@midnight": "0 0 * * *", "@hourly": "0 * * * *"]

    public init(_ expression: String) throws(CronError) {
        let trimmed = expression.trimmingCharacters(in: .whitespaces).lowercased()
        let text = Self.macros[trimmed] ?? trimmed
        let parts = text.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        guard parts.count == 5 else {
            throw CronError(message: "Expected 5 fields (minute hour day month weekday), found \(parts.count)")
        }
        self.expression = expression.trimmingCharacters(in: .whitespaces)
        minute = try Self.field(parts[0], "minute", 0...59, names: [])
        hour = try Self.field(parts[1], "hour", 0...23, names: [])
        dayOfMonth = try Self.field(parts[2], "day of month", 1...31, names: [])
        month = try Self.field(parts[3], "month", 1...12, names: Self.monthNames, nameOffset: 1)
        dayOfWeek = try Self.field(parts[4], "day of week", 0...7, names: Self.dayNames)
        // 7 is an alias for Sunday.
        if dayOfWeek.values.contains(7) { dayOfWeek.values.remove(7); dayOfWeek.values.insert(0) }
    }

    static func field(_ text: String, _ name: String, _ range: ClosedRange<Int>, names: [String], nameOffset: Int = 0) throws(CronError) -> Field {
        func number(_ s: String) throws(CronError) -> Int {
            if let n = Int(s) {
                guard range.contains(n) else { throw CronError(message: "\(n) is out of range for \(name) (\(range.lowerBound)–\(range.upperBound))") }
                return n
            }
            if let i = names.firstIndex(of: s) { return i + nameOffset }
            throw CronError(message: "“\(s)” is not a valid \(name)")
        }
        var values = Set<Int>()
        for part in text.split(separator: ",", omittingEmptySubsequences: false).map(String.init) {
            guard !part.isEmpty else { throw CronError(message: "Empty list item in \(name)") }
            let pieces = part.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
            guard pieces.count <= 2 else { throw CronError(message: "Too many “/” in \(name)") }
            var step = 1
            if pieces.count == 2 {
                guard let s = Int(pieces[1]), s > 0 else { throw CronError(message: "Step must be a positive number in \(name)") }
                step = s
            }
            let lower: Int, upper: Int
            if pieces[0] == "*" {
                (lower, upper) = (range.lowerBound, name == "day of week" ? 6 : range.upperBound)
            } else if pieces[0].contains("-") {
                let ends = pieces[0].split(separator: "-").map(String.init)
                guard ends.count == 2 else { throw CronError(message: "Bad range “\(pieces[0])” in \(name)") }
                (lower, upper) = (try number(ends[0]), try number(ends[1]))
                guard lower <= upper else { throw CronError(message: "Range \(ends[0])-\(ends[1]) runs backwards in \(name)") }
            } else {
                lower = try number(pieces[0])
                upper = pieces.count == 2 ? (name == "day of week" ? 6 : range.upperBound) : lower
            }
            values.formUnion(stride(from: lower, through: upper, by: step))
        }
        let full = Set(range.lowerBound...(name == "day of week" ? 6 : range.upperBound))
        return Field(name: name, range: range, values: values, isWildcard: text.hasPrefix("*") && values.isSuperset(of: full), source: text)
    }

    /// Classic cron rule: if both day fields are restricted, a day matches when EITHER does.
    func matchesDay(_ dom: Int, _ dow: Int) -> Bool {
        switch (dayOfMonth.isWildcard, dayOfWeek.isWildcard) {
        case (true, true): true
        case (true, false): dayOfWeek.values.contains(dow)
        case (false, true): dayOfMonth.values.contains(dom)
        case (false, false): dayOfMonth.values.contains(dom) || dayOfWeek.values.contains(dow)
        }
    }

    /// The next `count` times strictly after `date`, in the given calendar's time zone.
    public func next(_ count: Int, after date: Date, calendar: Calendar = .current) -> [Date] {
        var results: [Date] = []
        var c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date.addingTimeInterval(60))
        c.second = 0
        let minutes = minute.values.sorted(), hours = hour.values.sorted()
        let startYear = c.year!
        // Eight years always contains a leap day, so a schedule that never fires stops here.
        while results.count < count && c.year! - startYear <= 8 {
            // Advance month by month, day by day, hour by hour: skipping whole units keeps this fast.
            guard month.values.contains(c.month!) else { c = nextUnit(c, .month, calendar); continue }
            guard let day = calendar.date(from: DateComponents(year: c.year, month: c.month, day: c.day)),
                  calendar.component(.month, from: day) == c.month else { c = nextUnit(c, .month, calendar); continue }
            let dow = calendar.component(.weekday, from: day) - 1
            guard matchesDay(c.day!, dow) else { c = nextUnit(c, .day, calendar); continue }
            guard let h = hours.first(where: { $0 >= c.hour! }) else { c = nextUnit(c, .day, calendar); continue }
            if h != c.hour! { c.hour = h; c.minute = 0 }
            guard let m = minutes.first(where: { $0 >= c.minute! }) else { c = nextUnit(c, .hour, calendar); continue }
            c.minute = m
            if let d = calendar.date(from: c), calendar.component(.hour, from: d) == c.hour { results.append(d) }
            c.minute! += 1
            if c.minute! > 59 { c = nextUnit(c, .hour, calendar) }
        }
        return results
    }

    private func nextUnit(_ c: DateComponents, _ unit: Calendar.Component, _ calendar: Calendar) -> DateComponents {
        var c = c
        switch unit {
        case .month: c.month! += 1; c.day = 1; c.hour = 0; c.minute = 0
            if c.month! > 12 { c.month = 1; c.year! += 1 }
        case .day: c.day! += 1; c.hour = 0; c.minute = 0
            let days = calendar.range(of: .day, in: .month, for: calendar.date(from: DateComponents(year: c.year, month: c.month, day: 1))!)!.count
            if c.day! > days { c.day = 1; c.month! += 1; if c.month! > 12 { c.month = 1; c.year! += 1 } }
        default: c.hour! += 1; c.minute = 0
            if c.hour! > 23 { c.hour = 0; return nextUnit(c, .day, calendar).with(hour: 0) }
        }
        return c
    }
}

extension DateComponents {
    fileprivate func with(hour: Int) -> DateComponents { var c = self; c.hour = hour; c.minute = 0; return c }
}
