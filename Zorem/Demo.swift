import Foundation
import ZoremCore

/// Answers in-process for UI tests and screenshots (`-demo`), so they never touch a server.
enum Demo {
    static let api = API(base: URL(string: "https://zorem.invalid")!) { request in
        let path = request.url?.path ?? ""; let post = request.httpMethod == "POST"
        let place = #""slug":"demo-hotel","title":{"he":"מלון לדוגמה","en":"Sample hotel"},"place":{"he":"אילת","en":"Eilat"},"status":"DEMO","price":{"amount":500,"currency":"ILS","unit":"room_night","checkedAt":"2026-12-01"},"coords":{"lat":29.55,"lng":34.95}"#
        let json: String
        if path == "/api/catalog" { json = #"{"places":[{"# + place + #","kind":"hotel","isAbroad":false,"featured":true,"image":null}]}"# }
        else if path.hasPrefix("/api/catalog/") { json = "{" + place + #","hotelSlug":"demo-hotel","images":[],"summary":{"he":"נתוני הדגמה.","en":"Sample data."},"description":null,"amenities":["Pool"],"includes":[],"rooms":["Double room"],"address":null,"checkin":null,"checkout":null,"guardianConsent":true,"webPath":"/hotels/demo-hotel"}"# }
        else if post && path == "/api/trips" { json = #"{"code":"demo23"}"# }
        else if post { json = "{}" }
        else { json = #"{"code":"demo23","title":"Demo","emoji":"lake","stage":"DATES","members":[{"id":"1","name":"Dana","isOrganizer":true},{"id":"2","name":"Noa","isOrganizer":false}],"me":{"id":"1","name":"Dana","isOrganizer":true},"options":[{"id":"a","kind":"DATE","label":"10-14.8","meta":null,"proposedBy":"Dana","voters":["Dana"],"voteCount":1,"mine":true}]}"# }
        return (Data(json.utf8), 200)
    }
}
