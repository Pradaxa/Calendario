import Foundation

let rosterYear = 2027
let rosterTimezone = "Europe/Madrid"
let monthNames = ["Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio", "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"]
let weekdayNames = ["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"]
let weekdayInitials = ["L", "M", "X", "J", "V", "S", "D"]

func madridCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: rosterTimezone)!
    calendar.firstWeekday = 2
    return calendar
}

func keyFor(_ month: Int, _ day: Int, year: Int = rosterYear) -> String {
    String(format: "%04d-%02d-%02d", year, month, day)
}

func todayKey(_ date: Date = Date()) -> String {
    let c = madridCalendar().dateComponents([.year, .month, .day], from: date)
    return keyFor(c.month ?? 1, c.day ?? 1, year: c.year ?? rosterYear)
}

struct MonthInfo {
    let offset: Int
    let length: Int
    init(_ month: Int) {
        let calendar = madridCalendar()
        let date = calendar.date(from: DateComponents(year: rosterYear, month: month, day: 1, hour: 12))!
        offset = (calendar.component(.weekday, from: date) + 5) % 7
        length = calendar.range(of: .day, in: .month, for: date)!.count
    }
    var cells: Int { ((offset + length + 6) / 7) * 7 }
}

enum ShiftCode: String, Codable, CaseIterable {
    case morning = "M", afternoon = "T", weekend = "F", support = "A", off = "L", vacation = "V", worked = "W", unknown = "U", noOverlap = "N"
    static let choices: [Self] = [.morning, .afternoon, .off, .support, .weekend, .vacation]
    static let timed: [Self] = [.morning, .afternoon, .weekend, .support]
    var title: String {
        switch self {
        case .morning: "Mañana"
        case .afternoon: "Tarde"
        case .weekend: "Fin de semana"
        case .support: "Apoyo de sábado"
        case .off: "Libre"
        case .vacation: "Vacaciones"
        case .worked: "Trabajo sin turno definido"
        case .unknown: "Sin dato"
        case .noOverlap: "No coincide"
        }
    }
    var short: String {
        switch self {
        case .weekend: "Finde"
        case .support: "Apoyo"
        case .vacation: "Vac."
        case .worked: "Trabajo"
        case .unknown, .noOverlap: "–"
        default: title
        }
    }
    var symbol: String {
        switch self {
        case .morning: "sunrise"
        case .afternoon: "sun.horizon"
        case .weekend: "calendar.badge.clock"
        case .support: "person.2"
        case .off: "moon.zzz"
        case .vacation: "beach.umbrella"
        case .worked: "briefcase"
        case .unknown, .noOverlap: "minus"
        }
    }
    var range: Range<Int>? {
        switch self {
        case .morning: 540..<900
        case .afternoon: 900..<1260
        case .weekend: 540..<1260
        case .support: 600..<840
        default: nil
        }
    }
    var hours: String? { range.map(Self.display) }
    var numberOfHours: Int { range.map { $0.count / 60 } ?? 0 }
    var countsAsWorked: Bool { range != nil || self == .worked }
    static func display(_ range: Range<Int>) -> String {
        func time(_ minutes: Int) -> String { String(format: "%02d:%02d", minutes / 60, minutes % 60) }
        return time(range.lowerBound) + "–" + time(range.upperBound)
    }
    func overlap(_ other: Self) -> String? {
        guard let own = range, let teammate = other.range else { return nil }
        let start = max(own.lowerBound, teammate.lowerBound)
        let end = min(own.upperBound, teammate.upperBound)
        return start < end ? Self.display(start..<end) : nil
    }
}

enum Origin: String, Codable {
    case photo, forecast, pending, edit, holiday
    var title: String {
        switch self {
        case .photo: "Del cuadrante"
        case .forecast: "Estimado"
        case .pending: "Sin dato"
        case .edit: "Editado"
        case .holiday: "Sin asignar"
        }
    }
    var symbol: String {
        switch self {
        case .photo: "circle.fill"
        case .forecast: "circle"
        case .pending: "minus"
        case .edit: "diamond.fill"
        case .holiday: ""
        }
    }
}

struct ShiftValue: Codable, Equatable {
    var code: ShiftCode
    var label: String
    var hours: String?
    var origin: Origin
    init(code: ShiftCode, origin: Origin, holiday: String? = nil) {
        self.code = code
        label = code == .unknown && holiday != nil ? "Sin asignar" : code.title
        hours = code.hours
        self.origin = origin
    }
}
struct TeamMember: Codable, Equatable, Identifiable {
    var name: String
    var code: ShiftCode
    var label: String
    var hours: String?
    var id: String { name }
}
struct TeamDay: Codable, Equatable {
    var origin: Origin
    var members: [TeamMember]
}
struct RosterDay: Codable, Equatable, Identifiable {
    var date: String
    var holiday: String?
    var shift: ShiftValue
    var original: ShiftValue
    var team: TeamDay
    var id: String { date }
    var month: Int { Int(date.dropFirst(5).prefix(2)) ?? 1 }
    var day: Int { Int(date.suffix(2)) ?? 1 }
    var fullTitle: String {
        let info = MonthInfo(month)
        let weekday = (info.offset + day) % 7
        return "\(weekdayNames[weekday]), \(day) de \(monthNames[month - 1].lowercased())"
    }
    static func blank(_ month: Int, _ day: Int) -> Self {
        let value = ShiftValue(code: .unknown, origin: .pending)
        return .init(date: keyFor(month, day), holiday: nil, shift: value, original: value, team: .init(origin: .pending, members: []))
    }
    mutating func apply(_ code: ShiftCode) {
        shift = ShiftValue(code: code, origin: .edit, holiday: holiday)
        if code == .support && original.origin == .photo { shift.label = "Apoyo de sábado · mañana" }
    }
}

struct CalendarPayload: Codable, Equatable {
    static let marker = "mis-turnos.calendario.v1"
    var format = Self.marker
    var year = rosterYear
    var timezone = rosterTimezone
    var days: [RosterDay]
    var origins: [String: String] = Dictionary(uniqueKeysWithValues: [Origin.photo, .forecast, .pending, .edit, .holiday].map { ($0.rawValue, $0.title) })
    var teamOrigins: [String: String] = ["photo": "Del cuadrante", "forecast": "Estimado", "pending": "Sin dato", "holiday": "Festivo sin asignar"]
    var shifts: [String: String] = Dictionary(uniqueKeysWithValues: ShiftCode.allCases.filter { $0 != .noOverlap }.map { ($0.rawValue, $0 == .unknown ? "Sin asignar" : $0.title) })
    static let calendarKeys = (1...12).flatMap { month in (1...MonthInfo(month).length).map { keyFor(month, $0) } }

    func validated() throws -> Self {
        guard format == Self.marker, year == rosterYear, timezone == rosterTimezone,
              days.count == Self.calendarKeys.count, Set(days.map(\.date)) == Set(Self.calendarKeys),
              days.allSatisfy({ item in
                  item.shift.code != .noOverlap && item.original.code != .noOverlap &&
                  (item.holiday != nil || (item.shift.code != .worked && item.original.code != .worked)) &&
                  item.original.origin != .edit && item.shift.label.count <= 120 && item.original.label.count <= 120 &&
                  (item.holiday?.count ?? 0) <= 160 && item.team.members.count <= 24 &&
                  Set(item.team.members.map(\.name)).count == item.team.members.count &&
                  item.team.members.allSatisfy { !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.name.count <= 100 && $0.label.count <= 120 }
              }) else { throw CalendarError.invalid }
        var copy = self
        copy.days.sort { $0.date < $1.date }
        return copy
    }

    static func importJS(_ data: Data) throws -> Self {
        guard data.count <= 2_000_000, var text = String(data: data, encoding: .utf8) else { throw CalendarError.invalid }
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        var remainder = text[...].trimmingCharacters(in: .whitespacesAndNewlines)
        if remainder.hasPrefix("//"), let newline = remainder.firstIndex(of: "\n") {
            remainder = remainder[newline...].trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard remainder.hasPrefix("export default ") else { throw CalendarError.invalid }
        remainder = String(remainder.dropFirst("export default ".count)).trimmingCharacters(in: .whitespacesAndNewlines)
        if remainder.last == ";" { remainder.removeLast() }
        guard remainder.hasPrefix("{"), remainder.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix("}") else { throw CalendarError.invalid }
        return try JSONDecoder().decode(Self.self, from: Data(remainder.utf8)).validated()
    }

    func exportJS() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let encoded = try encoder.encode(self)
        let text = String(decoding: encoded, as: UTF8.self)
            .replacingOccurrences(of: "<", with: "\\u003c")
            .replacingOccurrences(of: "\u{2028}", with: "\\u2028")
            .replacingOccurrences(of: "\u{2029}", with: "\\u2029")
        return Data(("// Mis turnos · Calendario privado. Solo contiene datos.\nexport default " + text + ";\n").utf8)
    }

    var edits: [String: ShiftCode] {
        Dictionary(uniqueKeysWithValues: days.filter { $0.shift.origin == .edit }.map { (String($0.date.dropFirst(5)), $0.shift.code) })
    }
    mutating func apply(edits: [String: ShiftCode]) {
        for index in days.indices {
            guard let code = edits[String(days[index].date.dropFirst(5))], code != .noOverlap,
                code != .worked || days[index].holiday != nil else { continue }
            days[index].apply(code)
        }
    }
}

struct Backup: Codable {
    var format = "mis-turnos.2027.v1"
    var edits: [String: ShiftCode]
    static func decode(_ data: Data, for payload: CalendarPayload) throws -> Self {
        guard data.count <= 16_000 else { throw CalendarError.invalid }
        let copy = try JSONDecoder().decode(Self.self, from: data)
        let keys = Set(CalendarPayload.calendarKeys.map { String($0.dropFirst(5)) })
        let holidays = Set(payload.days.filter { $0.holiday != nil }.map { String($0.date.dropFirst(5)) })
        guard copy.format == "mis-turnos.2027.v1", copy.edits.allSatisfy({ key, code in
            keys.contains(key) && code != .noOverlap && (code != .worked || holidays.contains(key))
        }) else { throw CalendarError.invalid }
        return copy
    }
}

enum CalendarError: LocalizedError {
    case invalid, tooLarge
    var errorDescription: String? { self == .tooLarge ? "El archivo es demasiado grande." : "El archivo no es una copia válida de Mis turnos 2027." }
}

struct HourCounts {
    var roster = 0
    var forecast = 0
    var worked = 0
    var total: Int { roster + forecast }
    static func + (lhs: Self, rhs: Self) -> Self {
        .init(roster: lhs.roster + rhs.roster, forecast: lhs.forecast + rhs.forecast, worked: lhs.worked + rhs.worked)
    }
}

func statistics(_ days: [RosterDay], today: String) -> [ShiftCode: HourCounts] {
    var result: [ShiftCode: HourCounts] = [:]
    for day in days {
        let code = day.shift.code
        guard code.numberOfHours > 0 else { continue }
        if day.shift.origin == .forecast {
            result[code, default: .init()].forecast += code.numberOfHours
        } else {
            result[code, default: .init()].roster += code.numberOfHours
        }
        if day.date <= today { result[code, default: .init()].worked += code.numberOfHours }
    }
    return result
}

extension ShiftValue {
    enum CodingKeys: String, CodingKey { case code, label, hours, origin }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(code, forKey: .code)
        try c.encode(label, forKey: .label)
        try c.encode(hours, forKey: .hours)
        try c.encode(origin, forKey: .origin)
    }
}
extension TeamMember {
    enum CodingKeys: String, CodingKey { case name, code, label, hours }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encode(code, forKey: .code)
        try c.encode(label, forKey: .label)
        try c.encode(hours, forKey: .hours)
    }
}
extension RosterDay {
    enum CodingKeys: String, CodingKey { case date, holiday, shift, original, team }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(date, forKey: .date)
        try c.encode(holiday, forKey: .holiday)
        try c.encode(shift, forKey: .shift)
        try c.encode(original, forKey: .original)
        try c.encode(team, forKey: .team)
    }
}
