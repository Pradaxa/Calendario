import SwiftUI

struct SummaryView: View {
    let month: Int
    let payload: CalendarPayload?
    @Binding var darkMode: Bool
    let calendarImport: () -> Void
    let calendarExport: () -> Void
    let backupImport: () -> Void
    let backupExport: () -> Void
    let backupPaste: (String) -> String?
    let holidayEdit: (String) -> Void
    @State private var yearScope = false
    @State private var showHolidays = false
    @State private var backupText = ""
    @State private var backupProblem: String?
    @Environment(\.dynamicTypeSize) private var typeSize
    private var holidays: [RosterDay] { (payload?.days ?? []).filter { $0.holiday != nil } }
    private var holidayCount: Int { holidays.filter { $0.shift.origin == .edit && $0.shift.code.countsAsWorked }.count }
    private var days: [RosterDay] { (payload?.days ?? []).filter { yearScope || $0.month == month } }
    private var totals: [ShiftCode: HourCounts] { statistics(days, today: todayKey()) }
    private var total: HourCounts { totals.values.reduce(.init(), +) }

    var body: some View {
        List {
            if payload != nil {
                Section("Estadísticas") {
                    Picker("Periodo", selection: $yearScope) {
                        Text(monthNames[month - 1]).tag(false)
                        Text("Todo 2027").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("summary-scope")
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 16) { hours("Total trabajado", total.worked, icon: "clock"); Divider(); hours("Horas previstas", total.total, icon: "calendar.badge.clock") }
                        VStack(alignment: .leading, spacing: 15) { hours("Total trabajado", total.worked, icon: "clock"); hours("Horas previstas", total.total, icon: "calendar.badge.clock") }
                    }.padding(.vertical, 4)
                    table
                    Text("Cuadrante incluye tus cambios. Las horas trabajadas se suman al llegar el día del turno.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Section {
                Toggle(isOn: $darkMode) { Label("Modo oscuro", systemImage: "moon") }
                    .toggleStyle(.switch).tint(.green).accessibilityIdentifier("dark-mode")
                if payload != nil {
                    holidayHeader
                    if showHolidays { holidayRows }
                    cycleDisclosure
                }
            }
            Section {
                if payload != nil {
                    Button(action: calendarExport) {
                        row("Exportar calendario", subtitle: "Todo 2027 en un archivo .js", icon: "square.and.arrow.up")
                    }.accessibilityIdentifier("export-calendar")
                }
                Button(action: calendarImport) {
                    row("Importar calendario", subtitle: "Abre el .js exportado por Mis turnos", icon: "square.and.arrow.down")
                }.accessibilityIdentifier("import-calendar-summary")
                if payload != nil {
                    DisclosureGroup {
                        TextField("Pega el contenido de tu copia", text: $backupText, axis: .vertical)
                            .lineLimit(2...4).autocorrectionDisabled().textInputAutocapitalization(.never)
                            .accessibilityIdentifier("backup-text")
                        if let backupProblem { Text(backupProblem).font(.caption).foregroundStyle(.secondary) }
                        Button("Revisar copia pegada", systemImage: "checkmark.circle") {
                            backupProblem = backupPaste(backupText)
                            if backupProblem == nil { backupText = "" }
                        }.disabled(backupText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        Button("Abrir copia desde Archivos", systemImage: "doc.badge.plus", action: backupImport).accessibilityIdentifier("import-backup")
                        Button("Guardar copia", systemImage: "square.and.arrow.up", action: backupExport).accessibilityIdentifier("export-backup")
                            .disabled(payload?.edits.isEmpty ?? true)
                    } label: {
                        row("Copia de tus cambios", subtitle: "Importa o guarda tus cambios", icon: "doc.on.doc")
                    }.accessibilityIdentifier("backups")
                }
            } footer: {
                Text("Los cambios se guardan en este iPhone.")
            }
        }
        .listStyle(.insetGrouped)
    }

    private func hours(_ label: String, _ value: Int, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(label, systemImage: icon).font(.caption.weight(.medium)).foregroundStyle(.secondary)
            Text("\(value) h").font(.title2.weight(.bold).monospacedDigit()).contentTransition(.numericText())
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private var table: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Horas por turno").font(.subheadline.weight(.semibold))
            if typeSize.isAccessibilitySize {
                ForEach(ShiftCode.timed, id: \.self) { code in
                    let count = totals[code] ?? .init()
                    VStack(alignment: .leading, spacing: 3) {
                        Text(code.short).font(.headline)
                        Text("Cuadrante: \(count.roster) h · Estimadas: \(count.forecast) h · Trabajadas: \(count.worked) h").foregroundStyle(.secondary)
                    }
                }
            } else {
                Grid(alignment: .trailing, horizontalSpacing: 9, verticalSpacing: 8) {
                    GridRow {
                        Text("Turno").gridColumnAlignment(.leading)
                        Text("Cuadrante")
                        Text("Estimadas")
                        Text("Trabajadas")
                    }.font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    ForEach(ShiftCode.timed, id: \.self) { code in
                        let count = totals[code] ?? .init()
                        GridRow {
                            HStack(spacing: 4) {
                                Circle().fill(code.color).frame(width: 6, height: 6)
                                Text(code.short)
                            }.gridColumnAlignment(.leading)
                            Text("\(count.roster) h")
                            Text("\(count.forecast) h")
                            Text("\(count.worked) h")
                        }.accessibilityElement(children: .combine)
                    }
                    Divider().gridCellUnsizedAxes(.horizontal)
                    GridRow {
                        Text("Total").gridColumnAlignment(.leading)
                        Text("\(total.roster) h")
                        Text("\(total.forecast) h")
                        Text("\(total.worked) h")
                    }.fontWeight(.semibold)
                }.font(.caption.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.70)
            }
        }.padding(.vertical, 4)
    }

    private func row(_ title: String, subtitle: String? = nil, icon: String) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: icon).foregroundStyle(Color.accentColor).frame(width: 21)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).foregroundStyle(.primary)
                if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary) }
            }
        }.padding(.vertical, 3)
    }

    private var holidayHeader: some View {
        Button {
            withAnimation(.smooth(duration: 0.2)) { showHolidays.toggle() }
        } label: {
            HStack {
                row("Festivos trabajados", subtitle: "Galicia · \(holidays.count) fechas", icon: "calendar.badge.checkmark")
                Spacer()
                Text("\(holidayCount) / 4").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(holidayCount > 4 ? Color.orange : .secondary)
                Image(systemName: showHolidays ? "chevron.down" : "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("holidays")
    }
    @ViewBuilder private var holidayRows: some View {
        if holidayCount > 4 { Label("Has asignado más de 4 festivos.", systemImage: "exclamationmark.circle").foregroundStyle(.orange) }
        ForEach(holidays) { item in
            Button { holidayEdit(item.date) } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.holiday ?? "Festivo").font(.subheadline).foregroundStyle(.primary)
                        Text("\(item.day) \(monthNames[item.month - 1].prefix(3).lowercased())").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(item.shift.code == .unknown ? "Sin asignar" : item.shift.code.short).font(.caption).foregroundStyle(.secondary)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("holiday-\(item.date)")
        }
        Text("No incluye los dos festivos municipales.").font(.caption).foregroundStyle(.secondary)
        Link("BOE", destination: URL(string: "https://www.boe.es/buscar/doc.php?id=BOE-A-2026-21254")!)
        Link("Diario Oficial de Galicia", destination: URL(string: "https://www.xunta.gal/dog/Publicados/2026/20260702/AnuncioG0767-250626-0001_es.html")!)
    }

    private var cycleDisclosure: some View {
        DisclosureGroup {
            let weeks = cycleWeeks()
            ForEach(Array(weeks.enumerated()), id: \.offset) { index, codes in
                VStack(alignment: .leading, spacing: 6) {
                    Text("Semana \(index + 1)").font(.subheadline.weight(.semibold))
                    HStack(spacing: 5) {
                        ForEach(Array(codes.enumerated()), id: \.offset) { weekday, code in
                            VStack(spacing: 4) {
                                Text(weekdayInitials[weekday]).font(.caption2).foregroundStyle(.secondary)
                                Text(code == .unknown ? "–" : code.rawValue).font(.caption2.weight(.bold))
                                    .foregroundStyle(code == .unknown ? Color.secondary : .black)
                                    .frame(maxWidth: .infinity, minHeight: 19)
                                    .background(code == .unknown ? .clear : code.color, in: .rect(cornerRadius: 4))
                                    .accessibilityLabel("\(weekdayNames[(weekday + 1) % 7]): \(code.title)")
                            }
                        }
                    }
                }.padding(.vertical, 4)
            }
        } label: {
            row("El ciclo de 4 semanas", subtitle: "Se repite desde el primer lunes", icon: "arrow.trianglehead.clockwise.rotate.90")
        }.accessibilityIdentifier("cycle")
    }

    private func cycleWeeks() -> [[ShiftCode]] {
        let start = (7 - MonthInfo(1).offset) % 7
        let entries = Array((payload?.days ?? []).dropFirst(start))
        let cycle = (0..<28).map { position -> ShiftCode in
            let samples = stride(from: position, to: entries.count, by: 28).map { entries[$0] }
            let known = samples.filter { $0.original.origin == .forecast && $0.holiday == nil && $0.original.code != .unknown }
            if let forecast = known.first { return forecast.original.code }
            return samples.first(where: { $0.holiday == nil && $0.original.code != .unknown })?.original.code ?? .unknown
        }
        return stride(from: 0, to: 28, by: 7).map { Array(cycle[$0..<($0 + 7)]) }
    }
}
