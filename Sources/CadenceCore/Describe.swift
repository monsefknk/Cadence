extension Cron {
    static let monthLabels = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    static let dayLabels = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    /// A plain-English description, e.g. "Every 15 minutes, 09:00–17:59, Monday through Friday".
    public var description: String {
        var parts: [String] = []
        let mins = minute.values.sorted(), hrs = hour.values.sorted()

        if mins.count == 1 && hrs.count == 1 {
            parts.append("At \(time(hrs[0], mins[0]))")
        } else if mins.count == 1 && hrs.count < 24 && hrs.count <= 4 {
            parts.append("At " + list(hrs.map { time($0, mins[0]) }))
        } else {
            if minute.isWildcard { parts.append("Every minute") }
            else if let step = step(of: mins, in: 0...59) { parts.append(step == 1 ? "Every minute" : "Every \(step) minutes") }
            else if mins.count == 1 { parts.append(mins[0] == 0 ? "Every hour, on the hour" : "At \(mins[0]) minutes past the hour") }
            else { parts.append("At minutes " + list(mins.map(String.init))) }

            if !hour.isWildcard {
                if let (a, b) = contiguous(hrs), hrs.count > 1 { parts.append("\(time(a, 0))–\(time(b, 59))") }
                else if let step = step(of: hrs, in: 0...23) { parts.append("every \(step) hours") }
                else { parts.append("during hour" + (hrs.count > 1 ? "s " : " ") + list(hrs.map { time($0, 0) })) }
            }
        }

        let dom = dayOfMonth.values.sorted(), dow = dayOfWeek.values.sorted()
        var dayParts: [String] = []
        if !dayOfMonth.isWildcard { dayParts.append("on day" + (dom.count > 1 ? "s " : " ") + list(dom.map(String.init)) + " of the month") }
        if !dayOfWeek.isWildcard {
            if let (a, b) = contiguous(dow), dow.count > 2 { dayParts.append("\(Self.dayLabels[a]) through \(Self.dayLabels[b])") }
            else { dayParts.append("on " + list(dow.map { Self.dayLabels[$0] })) }
        }
        if !dayParts.isEmpty { parts.append(dayParts.joined(separator: " or ")) }
        if !month.isWildcard { parts.append("in " + list(month.values.sorted().map { Self.monthLabels[$0 - 1] })) }
        return parts.joined(separator: ", ")
    }

    private func time(_ h: Int, _ m: Int) -> String { (h < 10 ? "0" : "") + "\(h):" + (m < 10 ? "0" : "") + "\(m)" }

    private func list(_ items: [String]) -> String {
        switch items.count {
        case 0: ""
        case 1: items[0]
        default: items.dropLast().joined(separator: ", ") + " and " + items.last!
        }
    }

    private func contiguous(_ v: [Int]) -> (Int, Int)? {
        guard let first = v.first, let last = v.last, last - first + 1 == v.count else { return nil }
        return (first, last)
    }

    /// If the values are 0, s, 2s, … covering the range, returns s.
    private func step(of v: [Int], in range: ClosedRange<Int>) -> Int? {
        guard v.count > 1, v.first == range.lowerBound else { return nil }
        let s = v[1] - v[0]
        guard zip(v, v.dropFirst()).allSatisfy({ $1 - $0 == s }), v.last! + s > range.upperBound else { return nil }
        return s
    }
}
