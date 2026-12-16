import ArgumentParser
import CadenceCore
import Foundation

@main
struct Cadence: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Explain a cron expression and show when it runs next.")

    @Argument(help: "A cron expression, quoted: \"*/15 9-17 * * 1-5\", or a macro like @daily.") var expression: String
    @Option(name: .shortAndLong, help: "How many upcoming runs to list.") var count = 5
    @Option(help: "Time zone identifier, e.g. Europe/Paris. Defaults to the system zone.") var timeZone: String?
    @Flag(help: "Disable colours.") var noColor = false

    mutating func run() throws {
        let cron: Cron
        do { cron = try Cron(expression) } catch {
            FileHandle.standardError.write(Data("cadence: \(error)\n".utf8))
            throw ExitCode.failure
        }
        var calendar = Calendar(identifier: .gregorian)
        if let id = timeZone {
            guard let zone = TimeZone(identifier: id) else { throw ValidationError("Unknown time zone \(id)") }
            calendar.timeZone = zone
        }
        let bold = noColor ? "" : "\u{1B}[1m", dim = noColor ? "" : "\u{1B}[2m", reset = noColor ? "" : "\u{1B}[0m"
        print("\(bold)\(cron.description)\(reset)")
        let formatter = DateFormatter()
        formatter.calendar = calendar; formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "EEE d MMM yyyy  HH:mm"
        let now = Date()
        for date in cron.next(count, after: now, calendar: calendar) {
            let rel = RelativeDateTimeFormatter().localizedString(for: date, relativeTo: now)
            print("  \(formatter.string(from: date))  \(dim)\(rel)\(reset)")
        }
    }
}
