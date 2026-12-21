import SwiftUI

extension ShiftCode {
    var color: Color {
        switch self {
        case .morning: Color(red: 0.24, green: 0.76, blue: 0.89)
        case .afternoon: Color(red: 1, green: 0.33, blue: 0.45)
        case .weekend: Color(red: 1, green: 0.69, blue: 0.28)
        case .support: Color(red: 1, green: 0.89, blue: 0.35)
        case .off: Color(red: 0.25, green: 0.84, blue: 0.42)
        case .vacation: Color(red: 0.76, green: 0.62, blue: 1)
        case .worked: Color(red: 1, green: 0.65, blue: 0.76)
        case .unknown, .noOverlap: .secondary
        }
    }
}
let holidayTint = Color(red: 1, green: 0.73, blue: 0.81)

struct CalendarView: View {
    @Binding var month: Int
    let showTeam: Bool
    let days: [RosterDay]
    let select: (String) -> Void
    let importCalendar: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    private var info: MonthInfo { MonthInfo(month) }
    private var monthDays: [Int: RosterDay] { Dictionary(uniqueKeysWithValues: days.filter { $0.month == month }.map { ($0.day, $0) }) }
    private var teamNames: [String] {
        var seen = Set<String>()
        return days.filter { $0.month == month }.flatMap { $0.team.members.map(\.name) }.filter { seen.insert($0).inserted }
    }
    private var columns: [GridItem] { Array(repeating: GridItem(.flexible(minimum: 0), spacing: 1), count: 7) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                header
                if days.isEmpty {
                    ContentUnavailableView {
                        Label("Importa tu calendario", systemImage: "calendar.badge.plus")
                    } description: {
                        Text("En la web, abre Resumen → Exportar calendario. Guarda el .js en Archivos y ábrelo aquí.")
                    } actions: {
                        Button(action: importCalendar) { Label("Importar calendario", systemImage: "square.and.arrow.down") }
                            .buttonStyle(.glassProminent)
                            .accessibilityIdentifier("import-calendar")
                    }
                    .padding(.vertical, 30)
                } else {
                    if typeSize.isAccessibilitySize { accessibleDays }
                    else { monthGrid }
                    if showTeam && !teamNames.isEmpty { teamKey }
                    legend
                }
            }
            .frame(maxWidth: 620)
            .padding(.horizontal, 15)
            .padding(.top, 12)
            .padding(.bottom, 20)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color(uiColor: .systemGroupedBackground))
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 5) {
            VStack(alignment: .leading, spacing: 3) {
                Text("2027").font(.caption.weight(.semibold)).foregroundStyle(.secondary).accessibilityHidden(true)
                Menu {
                    ForEach(1...12, id: \.self) { value in
                        Button { setMonth(value) } label: {
                            if month == value { Label(monthNames[value - 1], systemImage: "checkmark") }
                            else { Text(monthNames[value - 1]) }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(monthNames[month - 1]).font(.largeTitle.weight(.bold)).foregroundStyle(.primary)
                        Image(systemName: "chevron.down").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                }
                .accessibilityLabel("Elegir mes: \(monthNames[month - 1])")
                .accessibilityIdentifier("month-menu")
            }
            Spacer(minLength: 2)
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 5) {
                    Button { jumpToToday() } label: {
                        if typeSize > .large {
                            Label("Hoy", systemImage: "location.circle").labelStyle(.iconOnly).font(.subheadline.weight(.semibold))
                        } else {
                            Label("Hoy", systemImage: "location.circle").font(.subheadline.weight(.semibold))
                        }
                    }.buttonStyle(.glass).controlSize(.regular).accessibilityIdentifier("today")
                    arrow(-1, symbol: "chevron.left", text: "Mes anterior")
                    arrow(1, symbol: "chevron.right", text: "Mes siguiente")
                }
            }
        }
    }

    private func arrow(_ delta: Int, symbol: String, text: String) -> some View {
        Button { setMonth(month + delta) } label: { Image(systemName: symbol).font(.subheadline.weight(.semibold)) }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.regular)
            .disabled(!(1...12).contains(month + delta))
            .opacity((1...12).contains(month + delta) ? 1 : 0.45)
            .accessibilityLabel(text)
            .accessibilityIdentifier(delta < 0 ? "month-back" : "month-forward")
    }

    private var monthGrid: some View {
        let entries = monthDays
        let geometry = info
        return LazyVGrid(columns: columns, spacing: 1) {
            ForEach(Array(weekdayInitials.enumerated()), id: \.offset) { index, title in
                Text(title).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 26).background(cellBackground(index % 7 > 4))
                    .accessibilityHidden(true)
            }
            ForEach(0..<geometry.cells, id: \.self) { index in
                let number = index - geometry.offset + 1
                let weekend = index % 7 >= 5
                if let item = entries[number] { dayButton(item, weekend: weekend) }
                else {
                    Color.clear.frame(height: showTeam ? 75 : 55).background(cellBackground(weekend)).accessibilityHidden(true)
                }
            }
        }
        .background(Color(uiColor: .separator).opacity(0.7))
        .clipShape(.rect(cornerRadius: 19))
        .overlay { RoundedRectangle(cornerRadius: 19).strokeBorder(Color(uiColor: .separator).opacity(0.65), lineWidth: 0.5).allowsHitTesting(false) }
    }

    private var accessibleDays: some View {
        VStack(spacing: 6) {
            ForEach(days.filter { $0.month == month }) { item in
                Button { select(item.date) } label: {
                    HStack {
                        Text(item.fullTitle).foregroundStyle(.primary)
                        Spacer()
                        Text(item.shift.label).foregroundStyle(.secondary)
                    }.frame(minHeight: 44)
                }
                .buttonStyle(.glass)
                .accessibilityIdentifier("day-\(item.date)")
            }
        }
    }

    private func dayButton(_ item: RosterDay, weekend: Bool) -> some View {
        let isToday = item.date == todayKey()
        return Button { select(item.date) } label: {
            VStack(spacing: 3) {
                Text(String(item.day))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .frame(minWidth: 21, minHeight: 19)
                    .foregroundStyle(isToday ? Color.white : .primary)
                    .background(isToday ? Color.accentColor : .clear, in: Capsule())
                    .overlay(alignment: .trailing) {
                        if !item.shift.origin.symbol.isEmpty {
                            Image(systemName: item.shift.origin.symbol).font(.system(size: 4.5, weight: .bold)).foregroundStyle(.secondary).offset(x: 7)
                        }
                    }
                chip(item)
                if showTeam { memberDots(item) }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 2)
            .padding(.top, 4)
            .frame(maxWidth: .infinity)
            .frame(height: showTeam ? 75 : 55)
            .background(item.holiday != nil ? holidayTint.opacity(scheme == .dark ? 0.2 : 0.35) : cellBackground(weekend))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel([item.fullTitle, item.shift.label, item.holiday, item.shift.hours].compactMap { $0 }.joined(separator: ", "))
        .accessibilityValue(item.shift.origin.title)
        .accessibilityIdentifier("day-\(item.date)")
    }

    private func chip(_ item: RosterDay) -> some View {
        let empty = item.shift.code == .unknown
        let holiday = item.holiday != nil && empty
        return Text(holiday ? "Festivo" : item.shift.code.short)
            .font(.system(size: 9, weight: .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .foregroundStyle(empty && !holiday ? Color.secondary : Color.black.opacity(0.88))
            .frame(maxWidth: .infinity, minHeight: 15)
            .background(holiday ? holidayTint : empty ? .clear : item.shift.code.color, in: .rect(cornerRadius: 4))
    }

    private func memberDots(_ item: RosterDay) -> some View {
        HStack(spacing: 1) {
            ForEach(Array(item.team.members.prefix(4))) { member in
                let empty = member.code == .unknown || member.code == .noOverlap
                Text(empty ? "·" : String(member.name.prefix(1)))
                    .font(.system(size: 7, weight: .bold)).lineLimit(1)
                    .foregroundStyle(empty ? Color.secondary : .black)
                    .frame(minWidth: 7, maxWidth: 11, minHeight: 11)
                    .background(empty ? .clear : member.code.color, in: Circle())
            }
        }.accessibilityHidden(true)
    }
    private var teamKey: some View {
        HStack(spacing: 12) {
            Image(systemName: "person.2.fill").foregroundStyle(Color.accentColor)
            Text(teamNames.joined(separator: " · ")).foregroundStyle(.secondary)
        }.font(.footnote).frame(maxWidth: .infinity).accessibilityIdentifier("team-key")
    }

    private var legend: some View {
        VStack(spacing: 9) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 82), spacing: 7)], alignment: .leading, spacing: 8) {
                ForEach(ShiftCode.choices, id: \.self) { code in
                    Label { Text(code == .vacation ? code.title : code.short) } icon: { Circle().fill(code.color).frame(width: 7, height: 7) }
                        .accessibilityLabel([code.title, code.hours].compactMap { $0 }.joined(separator: ", "))
                }
                Label { Text("Festivo") } icon: { Circle().fill(holidayTint).frame(width: 7, height: 7) }
            }
            .font(.caption.weight(.medium))
            .padding(.horizontal, 7)
            HStack(spacing: 10) {
                ForEach([Origin.photo, .forecast, .edit, .pending], id: \.self) { origin in
                    HStack(spacing: 3) {
                        Image(systemName: origin.symbol).font(.system(size: 5, weight: .bold))
                        Text(origin == .photo ? "Cuadrante" : origin.title)
                    }
                }
            }
            .font(.caption2).foregroundStyle(.secondary)
        }
    }

    private func cellBackground(_ weekend: Bool) -> Color {
        Color(uiColor: weekend ? .tertiarySystemGroupedBackground : .secondarySystemGroupedBackground)
    }
    private func setMonth(_ value: Int) {
        guard (1...12).contains(value) else { return }
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.23)) { month = value }
    }
    private func jumpToToday() {
        let date = todayKey()
        setMonth(date < keyFor(1, 1) ? 1 : date > keyFor(12, 31) ? 12 : (Int(date.dropFirst(5).prefix(2)) ?? 1))
    }
}

struct DaySheet: View {
    let day: RosterDay
    let mode: DayMode
    let showTeam: Bool
    let save: (ShiftCode) -> Void
    let restore: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    private var choices: [ShiftCode] {
        var available = ShiftCode.choices
        if day.holiday != nil { available.append(.worked) }
        available.append(.unknown)
        return mode == .holiday ? available : available.filter { $0 != day.shift.code }
    }
    private var teamMatches: [String] {
        day.team.members.compactMap { member in day.shift.code.overlap(member.code).map { "\(member.name) (\($0))" } }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    current
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 10) {
                        ForEach(choices, id: \.self) { code in
                            Button { save(code) } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: mode == .holiday && day.shift.code == code ? "checkmark.circle.fill" : code.symbol)
                                        .foregroundStyle(code == .unknown ? Color.secondary : Color.primary)
                                        .overlay(alignment: .bottomTrailing) {
                                            if code != .unknown { Circle().fill(code.color).frame(width: 6, height: 6).offset(x: 2, y: 1) }
                                        }
                                        .font(.callout.weight(.medium))
                                        .frame(width: 20)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(code == .unknown ? (day.holiday == nil ? "Sin dato" : "Sin asignar") : code == .support ? "Apoyo" : code == .weekend ? "Finde" : code.title)
                                            .font(.subheadline.weight(.semibold))
                                        if let hours = code.hours { Text(hours).font(.caption2).foregroundStyle(.secondary) }
                                    }.multilineTextAlignment(.leading)
                                    Spacer(minLength: 0)
                                }
                                .foregroundStyle(.primary)
                                .padding(.vertical, 5)
                                .frame(maxWidth: .infinity, minHeight: 43, alignment: .leading)
                            }
                            .buttonStyle(.glass)
                            .tint(Color.primary)
                            .accessibilityIdentifier("shift-\(code.rawValue)")
                        }
                    }
                    if mode == .holiday && day.shift.origin == .edit {
                        Button("Restaurar dato inicial", systemImage: "arrow.counterclockwise", action: restore)
                            .buttonStyle(.glass)
                            .accessibilityIdentifier("restore-holiday")
                    }
                    if showTeam && mode == .edit && !day.team.members.isEmpty { team }
                }
                .padding(.horizontal, 19).padding(.vertical, 13)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle(day.fullTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar", systemImage: "xmark", action: { dismiss() }).labelStyle(.iconOnly).accessibilityIdentifier("close-day")
                }
            }
        }
    }
    private var current: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let name = day.holiday { Label(name, systemImage: "sparkle").font(.subheadline.weight(.medium)).foregroundStyle(Color.accentColor) }
            HStack(alignment: .firstTextBaseline) {
                Text(day.shift.label).font(.title2.weight(.bold))
                if let hours = day.shift.hours { Text(hours).font(.caption).foregroundStyle(.secondary) }
                Spacer(minLength: 0)
            }
            Text(day.shift.origin.title).font(.caption.weight(.medium)).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier("day-current")
    }
    private var team: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack {
                Label("Compañeras", systemImage: "person.2").font(.headline)
                Spacer()
                Text(day.team.origin.title).font(.caption).foregroundStyle(.secondary)
            }.padding(.bottom, 6)
            ForEach(day.team.members) { member in
                Divider()
                HStack {
                    Text(member.name).font(.subheadline.weight(.medium))
                    Spacer()
                    Circle().fill(member.code.color).frame(width: 7, height: 7)
                    VStack(alignment: .trailing) {
                        Text(member.label).font(.subheadline)
                        if let hours = member.hours { Text(hours).font(.caption2).foregroundStyle(.secondary) }
                    }
                }.padding(.vertical, 6)
            }
            if !teamMatches.isEmpty {
                Text((day.team.origin == .forecast || day.shift.origin == .forecast ? "Coincidencia estimada: " : "Coincides con: ") + teamMatches.joined(separator: ", "))
                    .font(.footnote).foregroundStyle(.secondary).padding(.top, 8)
            }
        }.frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier("day-team")
    }
}
