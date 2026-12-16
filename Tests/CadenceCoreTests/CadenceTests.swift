import Foundation
import Testing
@testable import CadenceCore

private let utc: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }()
private func date(_ s: String) -> Date { ISO8601DateFormatter().date(from: s)! }
private func iso(_ d: [Date]) -> [String] { d.map { ISO8601DateFormatter().string(from: $0) } }

@Suite struct ParsingTests {
    @Test func listsRangesStepsAndNames() throws {
        let c = try Cron("0,30 9-17/4 * jan-mar mon-fri")
        #expect(c.minute.values == [0, 30])
        #expect(c.hour.values == [9, 13, 17])
        #expect(c.month.values == [1, 2, 3])
        #expect(c.dayOfWeek.values == [1, 2, 3, 4, 5])
    }

    @Test func sundayAsSevenAndMacros() throws {
        #expect(try Cron("0 0 * * 7").dayOfWeek.values == [0])
        #expect(try Cron("@daily") .minute.values == [0])
        #expect(try Cron("@hourly").hour.isWildcard)
    }

    @Test(arguments: [
        ("* * * *", "Expected 5 fields (minute hour day month weekday), found 4"),
        ("60 * * * *", "60 is out of range for minute (0–59)"),
        ("* * * foo *", "“foo” is not a valid month"),
        ("*/0 * * * *", "Step must be a positive number in minute"),
        ("5-2 * * * *", "Range 5-2 runs backwards in minute"),
    ])
    func helpfulErrors(expression: String, message: String) {
        #expect(throws: CronError(message: message)) { try Cron(expression) }
    }
}

@Suite struct ScheduleTests {
    @Test func everyFifteenMinutesOnWeekdays() throws {
        // Friday 2026-12-18 17:50 UTC → next runs skip the weekend to Monday 09:00.
        let runs = try Cron("*/15 9-17 * * 1-5").next(3, after: date("2026-12-18T17:50:00Z"), calendar: utc)
        #expect(iso(runs) == ["2026-12-21T09:00:00Z", "2026-12-21T09:15:00Z", "2026-12-21T09:30:00Z"])
    }

    @Test func leapDay() throws {
        let runs = try Cron("0 12 29 2 *").next(2, after: date("2026-01-01T00:00:00Z"), calendar: utc)
        #expect(iso(runs) == ["2028-02-29T12:00:00Z", "2032-02-29T12:00:00Z"])
    }

    @Test func dayOfMonthOrDayOfWeek() throws {
        // Classic cron: restricted day-of-month AND day-of-week means either one matches.
        let runs = try Cron("0 0 13 * 5").next(3, after: date("2026-11-01T00:00:00Z"), calendar: utc)
        #expect(iso(runs) == ["2026-11-06T00:00:00Z", "2026-11-13T00:00:00Z", "2026-11-20T00:00:00Z"])
    }

    @Test func endOfYearRollover() throws {
        let runs = try Cron("30 23 31 12 *").next(1, after: date("2026-12-31T23:30:00Z"), calendar: utc)
        #expect(iso(runs) == ["2027-12-31T23:30:00Z"])
    }

    @Test func strictlyAfterAndNoDuplicates() throws {
        let runs = try Cron("* * * * *").next(3, after: date("2026-12-16T10:00:30Z"), calendar: utc)
        #expect(iso(runs) == ["2026-12-16T10:01:00Z", "2026-12-16T10:02:00Z", "2026-12-16T10:03:00Z"])
    }

    @Test func impossibleDateGivesNothing() throws {
        #expect(try Cron("0 0 31 2 *").next(1, after: date("2026-01-01T00:00:00Z"), calendar: utc).isEmpty)
    }

    @Test func matchesBruteForceMinuteByMinute() throws {
        // Walk every minute for 10 days and compare with next().
        for expr in ["*/7 */5 * * *", "15 3,15 1-10 * 2", "0 */2 * * 0,6", "45 23 * * *"] {
            let cron = try Cron(expr)
            let start = date("2026-02-25T00:00:00Z")
            var expected: [Date] = []
            var t = start.addingTimeInterval(60)
            while expected.count < 12 && t < start.addingTimeInterval(86400 * 40) {
                let c = utc.dateComponents([.minute, .hour, .day, .month, .weekday], from: t)
                if cron.minute.values.contains(c.minute!) && cron.hour.values.contains(c.hour!) && cron.month.values.contains(c.month!)
                    && cron.matchesDay(c.day!, c.weekday! - 1) { expected.append(t) }
                t.addTimeInterval(60)
            }
            #expect(cron.next(expected.count, after: start, calendar: utc) == expected, "\(expr)")
        }
    }
}

@Suite struct DescriptionTests {
    @Test(arguments: [
        ("*/15 9-17 * * 1-5", "Every 15 minutes, 09:00–17:59, Monday through Friday"),
        ("0 9 * * *", "At 09:00"),
        ("30 8,20 * * *", "At 08:30 and 20:30"),
        ("0 0 1 * *", "At 00:00, on day 1 of the month"),
        ("0 * * * *", "Every hour, on the hour"),
        ("* * * * *", "Every minute"),
        ("0 12 * * 0,6", "At 12:00, on Sunday and Saturday"),
        ("@yearly", "At 00:00, on day 1 of the month, in January"),
    ])
    func describes(expression: String, expected: String) throws {
        #expect(try Cron(expression).description == expected)
    }
}
