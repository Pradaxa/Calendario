import SwiftUI
import UniformTypeIdentifiers

@MainActor final class RosterStore: ObservableObject {
    @Published private(set) var payload: CalendarPayload?
    @Published var problem: String?
    private let file: URL?
    init() {
        let arguments = ProcessInfo.processInfo.arguments
#if DEBUG
        if arguments.contains("-reset-ui-settings") {
            UserDefaults.standard.set("light", forKey: "turnos-theme")
            UserDefaults.standard.set(false, forKey: "turnos-team")
        }
        if arguments.contains("-synthetic-calendar") {
            file = nil
            payload = Self.fixture()
            return
        }
        if arguments.contains("-blank-calendar") {
            file = nil
            return
        }
        let filename = arguments.contains("-persistence-calendar") ? "ui-test.json" : "Calendario-2027.json"
#else
        let filename = "Calendario-2027.json"
#endif
        let directory = URL.applicationSupportDirectory.appending(path: "MisTurnos", directoryHint: .isDirectory)
        let path = directory.appending(path: filename)
        file = path
#if DEBUG
        if arguments.contains("-reset-persistence-calendar") { try? FileManager.default.removeItem(at: path) }
        if arguments.contains("-persistence-calendar"), !FileManager.default.fileExists(atPath: path.path) {
            save(Self.fixture())
            return
        }
#endif
        guard FileManager.default.fileExists(atPath: path.path) else { return }
        do {
            payload = try JSONDecoder().decode(CalendarPayload.self, from: Data(contentsOf: path)).validated()
        } catch {
            problem = "No se pudo abrir el calendario guardado. Puedes importar otra copia."
        }
    }
    func importCalendar(_ incoming: CalendarPayload) {
        var updated = incoming
        updated.apply(edits: payload?.edits ?? [:])
        save(updated)
    }
    func importBackup(_ backup: Backup) {
        guard var data = payload else { return }
        data.apply(edits: backup.edits.merging(data.edits) { _, current in current })
        save(data)
    }
    func set(_ code: ShiftCode, on date: String) {
        guard var data = payload, let index = data.days.firstIndex(where: { $0.date == date }) else { return }
        guard code != .noOverlap, code != .worked || data.days[index].holiday != nil else { return }
        data.days[index].apply(code)
        save(data)
    }
    func restoreHoliday(_ date: String) {
        guard var data = payload, let index = data.days.firstIndex(where: { $0.date == date && $0.holiday != nil }) else { return }
        let original = data.days[index].original
        data.days[index].shift = original
        save(data)
    }
    private func save(_ data: CalendarPayload) {
        do {
            if let file {
                try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try JSONEncoder().encode(data).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            }
            payload = data
        } catch { problem = "No se pudieron guardar los cambios. Vuelve a intentarlo." }
    }
#if DEBUG
    static func fixture() -> CalendarPayload {
        var days = (1...12).flatMap { m in (1...MonthInfo(m).length).map { RosterDay.blank(m, $0) } }
        let codes: [ShiftCode] = [.morning, .afternoon, .off, .vacation, .support, .weekend]
        for index in days.indices {
            if index % 9 == 0 { days[index].holiday = "Festivo de prueba" }
            let value = ShiftValue(code: codes[index % codes.count], origin: index < 90 ? .photo : .forecast)
            days[index].shift = value
            days[index].original = value
            days[index].team = .init(origin: .photo, members: zip(["Ana", "Blanca", "Clara"], [ShiftCode.morning, .off, .weekend]).map { name, code in
                TeamMember(name: name, code: code, label: code.title, hours: code.hours)
            })
        }
        return CalendarPayload(days: days)
    }
#endif
}

struct ExportDocument: FileDocument {
    static let javaScript = UTType(filenameExtension: "js") ?? .plainText
    static var readableContentTypes: [UTType] { [javaScript, .json, .plainText] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct BackupPreview: Identifiable {
    let backup: Backup
    var id: String { "backup-preview" }
}
enum Destination: Hashable { case calendar, summary }
enum DayMode: String { case edit, holiday }
struct ActiveDay: Identifiable {
    let date: String
    let mode: DayMode
    var id: String { date + mode.rawValue }
}
enum ImportSelection: Identifiable {
    case calendar(CalendarPayload), backup(Backup)
    var id: String { switch self { case .calendar: "calendar"; case .backup: "backup" } }
    var detail: String {
        switch self {
        case .calendar(let data): "\(data.days.count) días. Se conservan los cambios que ya hayas hecho en el iPhone."
        case .backup(let data): "\(data.edits.count) días editados. Se conservan los cambios que ya hayas hecho en el iPhone."
        }
    }
    var title: String { switch self { case .calendar: "Importar calendario"; case .backup: "Importar copia" } }
}

@main struct TurnosApp: App {
    @StateObject private var store = RosterStore()
    @AppStorage("turnos-theme") private var dark = "system"
    var body: some Scene {
        WindowGroup {
            RootView(dark: $dark)
                .environmentObject(store)
                .preferredColorScheme(dark == "system" ? nil : dark == "dark" ? .dark : .light)
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var store: RosterStore
    @Binding var dark: String
    @AppStorage("turnos-team") private var showTeam = false
    @State private var destination = Destination.calendar
    @State private var month: Int = {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-january-preview") { return 1 }
#endif
        let now = todayKey()
        return now < keyFor(1, 1) ? 1 : now > keyFor(12, 31) ? 12 : (Int(now.dropFirst(5).prefix(2)) ?? 1)
    }()
    @State private var day: ActiveDay?
    @State private var importing = false
    @State private var importType: UTType = ExportDocument.javaScript
    @State private var pending: ImportSelection?
    @State private var exporting = false
    @State private var exportType: UTType = ExportDocument.javaScript
    @State private var exportName = "mis-turnos-2027.js"
    @State private var document: ExportDocument?
    @State private var notice: String?
    @State private var pastedBackup: Backup?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        TabView(selection: $destination) {
            Tab("Calendario", systemImage: "calendar", value: Destination.calendar) {
                NavigationStack {
                    CalendarView(month: $month, showTeam: showTeam, days: store.payload?.days ?? [],
                                 select: { day = .init(date: $0, mode: .edit) }, importCalendar: { open(ExportDocument.javaScript) })
                        .navigationTitle("Mis turnos")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button { showTeam.toggle() } label: {
                                    Label("Compañeras", systemImage: showTeam ? "person.2.fill" : "person.2")
                                }
                                .tint(showTeam ? Color.accentColor : nil)
                                .accessibilityValue(showTeam ? "Sí" : "No")
                                .accessibilityIdentifier("team-toggle")
                            }
                        }
                }
                .accessibilityIdentifier("calendar-tab")
            }
            Tab("Resumen", systemImage: "chart.bar.xaxis", value: Destination.summary) {
                NavigationStack {
                    SummaryView(month: month, payload: store.payload,
                                darkMode: Binding(get: { dark == "dark" || (dark == "system" && scheme == .dark) }, set: { dark = $0 ? "dark" : "light" }),
                                calendarImport: { open(ExportDocument.javaScript) }, calendarExport: { export(ExportDocument.javaScript) },
                                backupImport: { open(.json) }, backupExport: { export(.json) },
                                backupPaste: { text in
                                    guard let payload = store.payload else { return "Importa primero el calendario." }
                                    do {
                                        pastedBackup = try Backup.decode(Data(text.utf8), for: payload)
                                        return nil
                                    } catch { return "No se pudo leer la copia. Comprueba que la has pegado entera." }
                                },
                                holidayEdit: { day = .init(date: $0, mode: .holiday) })
                        .navigationTitle("Resumen")
                        .navigationBarTitleDisplayMode(.inline)
                }
            }
        }
        .tint(Color.accentColor)
        .sheet(item: $day) { selection in
            if let item = store.payload?.days.first(where: { $0.date == selection.date }) {
                DaySheet(day: item, mode: selection.mode, showTeam: showTeam) { code in
                    store.set(code, on: item.date)
                    day = nil
                } restore: {
                    store.restoreHoliday(item.date)
                    day = nil
                }
                .presentationDragIndicator(.visible)
            }
        }
        .sheet(item: Binding<BackupPreview?>(get: { pastedBackup.map(BackupPreview.init) }, set: { if $0 == nil { pastedBackup = nil } })) { preview in
            NavigationStack {
                VStack(alignment: .leading, spacing: 12) {
                    Text("\(preview.backup.edits.count) días editados.").font(.title2.weight(.bold))
                    Text("Se conservan los turnos que ya hayas cambiado en el iPhone.").foregroundStyle(.secondary)
                    Spacer()
                }.padding(22)
                .navigationTitle("Revisar copia")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { pastedBackup = nil } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Importar") { store.importBackup(preview.backup); pastedBackup = nil }
                    }
                }
            }.presentationDetents([.medium, .large])
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: importType == .json ? [.json, .plainText] : [ExportDocument.javaScript, .plainText], onCompletion: readFile)
        .fileExporter(isPresented: $exporting, document: document, contentType: exportType, defaultFilename: exportName) { result in
            if case .failure(let error) = result { notice = error.localizedDescription }
        }
        .alert(item: $pending) { item in
            Alert(title: Text(item.title), message: Text(item.detail), primaryButton: .default(Text("Importar")) {
                switch item {
                case .calendar(let data): store.importCalendar(data)
                case .backup(let data): store.importBackup(data)
                }
            }, secondaryButton: .cancel(Text("Cancelar")))
        }
        .alert("Mis turnos", isPresented: Binding(get: { notice != nil || store.problem != nil }, set: { if !$0 { notice = nil; store.problem = nil } })) {
            Button("Aceptar", role: .cancel) {}
        } message: { Text(notice ?? store.problem ?? "") }
    }

    private func open(_ type: UTType) { importType = type; importing = true }
    private func readFile(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let limit = importType == .json ? 16_000 : 2_000_000
            let file = try FileHandle(forReadingFrom: url)
            defer { try? file.close() }
            let data = try file.read(upToCount: limit + 1) ?? Data()
            guard data.count <= limit else { throw CalendarError.tooLarge }
            if importType == .json, let payload = store.payload {
                pending = .backup(try Backup.decode(data, for: payload))
            } else {
                pending = .calendar(try CalendarPayload.importJS(data))
            }
        } catch {
            let nsError = error as NSError
            guard !(nsError.domain == NSCocoaErrorDomain && nsError.code == NSUserCancelledError) else { return }
            notice = (error as? CalendarError)?.errorDescription ?? "No se pudo leer una copia válida de Mis turnos 2027."
        }
    }
    private func export(_ type: UTType) {
        guard let payload = store.payload else { return }
        do {
            let data = try type == .json ? JSONEncoder().encode(Backup(edits: payload.edits)) : payload.exportJS()
            document = .init(data: data)
            exportType = type
            exportName = type == .json ? "mis-turnos-2027.json" : "mis-turnos-2027.js"
            exporting = true
        } catch { notice = "No se pudo crear el archivo." }
    }
}
