import Foundation
import XCTest
@testable import MisTurnos

final class CalendarTests: XCTestCase {
    private func fixture() -> CalendarPayload {
        var days = (1...12).flatMap { m in (1...MonthInfo(m).length).map { RosterDay.blank(m, $0) } }
        days[3].apply(.morning)
        days[4].original = .init(code: .weekend, origin: .forecast)
        days[4].shift = days[4].original
        days[5].holiday = "Festivo sintético"
        days[5].apply(.worked)
        days[3].team = TeamDay(origin: .photo, members: [TeamMember(name: "Ángela <Test>", code: .morning, label: "Mañana", hours: "09:00–15:00")])
        return CalendarPayload(days: days)
    }
    func testMonthGeometryAndMadridTime() throws {
        XCTAssertEqual(MonthInfo(1).offset, 4)
        XCTAssertEqual(MonthInfo(2).length, 28)
        XCTAssertEqual(MonthInfo(5).cells, 42)
        XCTAssertEqual(CalendarPayload.calendarKeys.count, 365)
        XCTAssertEqual(CalendarPayload.calendarKeys.last, "2027-12-31")
        let utc = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-31T23:59:00Z"))
        XCTAssertEqual(todayKey(utc), "2027-01-01")
    }
    func testCalendarJSRoundTrip() throws {
        let input = fixture()
        let output = try input.exportJS()
        XCTAssertTrue(String(decoding: output, as: UTF8.self).contains("\\u003cTest>"))
        XCTAssertTrue(String(decoding: output, as: UTF8.self).contains("\"holiday\" : null"))
        XCTAssertEqual(try CalendarPayload.importJS(output), input)
        XCTAssertEqual(input.edits, ["01-04": .morning, "01-06": .worked])
    }
    func testRejectsExtraCodeDuplicateDatesAndWrongYear() throws {
        let valid = try fixture().exportJS()
        XCTAssertThrowsError(try CalendarPayload.importJS(valid + Data("console.log(1)".utf8)))
        XCTAssertThrowsError(try CalendarPayload.importJS(Data("export default (()=>({}))();".utf8)))
        var calendar = fixture()
        calendar.days[2] = calendar.days[1]
        XCTAssertThrowsError(try CalendarPayload.importJS(calendar.exportJS()))
        calendar = fixture()
        calendar.year = 2028
        XCTAssertThrowsError(try calendar.validated())
    }
    func testBackupFormatMergeAndStatistics() throws {
        var data = fixture()
        let file = Data(#"{"format":"mis-turnos.2027.v1","edits":{"01-04":"T","01-05":"M"}}"#.utf8)
        let copy = try Backup.decode(file, for: data)
        data.apply(edits: copy.edits.merging(data.edits) { _, local in local })
        XCTAssertEqual(data.days[3].shift.code, .morning)
        XCTAssertEqual(data.days[4].shift.code, .morning)
        XCTAssertEqual(data.days[4].original.code, .weekend)
        let counts = statistics(data.days, today: "2027-01-04")
        XCTAssertEqual(counts[.morning]?.roster, 12)
        XCTAssertEqual(counts[.morning]?.worked, 6)
        XCTAssertEqual(statistics(fixture().days, today: "2027-01-04")[.weekend]?.forecast, 12)
        XCTAssertThrowsError(try Backup.decode(Data(#"{"format":"mis-turnos.2027.v1","edits":{"02-30":"M"}}"#.utf8), for: data))
        XCTAssertEqual(ShiftCode.morning.overlap(.support), "10:00–14:00")
        XCTAssertNil(ShiftCode.morning.overlap(.afternoon))
    }
}
