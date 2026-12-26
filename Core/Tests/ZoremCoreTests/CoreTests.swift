import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import ZoremCore

private let tripJSON = #"{"code":"abc234","title":"Greece","emoji":"lake","stage":"DATES","members":[{"id":"1","name":"Dana","isOrganizer":true}],"me":null,"options":[{"id":"a","kind":"DATE","label":"Aug 1","meta":null,"proposedBy":"Dana","voters":[],"voteCount":0,"mine":false},{"id":"b","kind":"DATE","label":"Aug 8","meta":{},"proposedBy":"Dana","voters":["Dana"],"voteCount":1,"mine":true},{"id":"c","kind":"DATE","label":"Aug 9","meta":{"hotelSlug":"x"},"proposedBy":"Dana","voters":["Noa"],"voteCount":1,"mine":false}]}"#

@Test func readsTripAndPicksLeader() throws {
    let trip = try JSONDecoder().decode(Trip.self, from: Data(tripJSON.utf8))
    #expect(trip.leader(for: .dates)?.id == "b")
    #expect(trip.leader(for: .stay) == nil)
    #expect(trip.options(for: .decided).isEmpty)
}

@Test func findsTripCodes() {
    #expect(tripCode(from: " https://zorem.example/he/trip/abc234?x=1 ") == "abc234")
    #expect(tripCode(from: "ABC234") == "abc234")
    #expect(tripCode(from: "https://zorem.example/he/deals/abc234") == nil)
    #expect(tripCode(from: "ab") == nil)
    #expect(tripCode(from: "שלום") == nil)
}

@Test func keepsTypedNamesInTheirOwnDirection() {
    #expect(isolate("Eilat 2027") == "\u{2068}Eilat 2027\u{2069}")
    #expect("לנעול על \(isolate("Rome"))?" == "לנעול על \u{2068}Rome\u{2069}?")
    #expect(isolate("").isEmpty)
}

@Test func fallsBackToTheOtherLanguage() {
    #expect(Localized(he: "", en: "Athens").text(.he) == "Athens")
    #expect(Localized(he: "אתונה", en: "Athens").text(.he) == "אתונה")
}

@Test func sendsAndReportsErrors() async throws {
    let api = API(base: URL(string: "https://zorem.example")!) { r in
        #expect(r.httpMethod == "POST")
        #expect(r.url?.path == "/api/trips/abc234/options")
        let body = try JSONSerialization.jsonObject(with: r.httpBody!) as! [String: Any]
        #expect((body["meta"] as? [String: String])?["hotelSlug"] == "x")
        return (Data(#"{"error":"locked"}"#.utf8), 409)
    }
    await #expect(throws: APIError(status: 409, code: "locked")) { try await api.suggest("abc234", kind: "STAY", label: "X", hotelSlug: "x") }
}

/// Reads the real catalogue output of the site when CATALOG_JSON / DETAIL_JSON point at saved responses.
@Test func readsRealCatalogue() throws {
    let env = ProcessInfo.processInfo.environment
    guard let list = env["CATALOG_JSON"], let detail = env["DETAIL_JSON"] else { return }
    struct Places: Decodable { var places: [Place] }
    let places = try JSONDecoder().decode(Places.self, from: Data(contentsOf: URL(fileURLWithPath: list))).places
    #expect(places.count > 250)
    #expect(!search(places, query: "אילת").isEmpty)
    #expect(!search(places, query: "berlin", abroad: true).isEmpty)
    #expect(search(places, query: "berlin", abroad: false).isEmpty)
    let d = try JSONDecoder().decode(PlaceDetail.self, from: Data(contentsOf: URL(fileURLWithPath: detail)))
    #expect(!d.images.isEmpty)
}
