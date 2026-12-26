import SwiftUI
import ZoremCore

enum Config {
    static let demo = ProcessInfo.processInfo.arguments.contains("-demo")
    static let base: URL = {
        let s = Bundle.main.object(forInfoDictionaryKey: "ZoremBaseURL") as? String
        if let s, let u = URL(string: s), u.host?.isEmpty == false { return u }
        return URL(string: "https://zorem.invalid")!
    }()
}

/// Every visible string, in one place, in both languages.
struct Copy {
    let language: Language
    func callAsFunction(_ he: String, _ en: String) -> String { language == .he ? he : en }
    static var current: Copy { Copy(language: Bundle.main.preferredLocalizations.first == "en" ? .en : .he) }
}

@Observable @MainActor
final class AppModel {
    let api: API
    let copy = Copy.current
    var places: [Place] = []
    var loadFailed = false
    var tab = 0
    var openTrip: String?
    /// Trips this phone created or joined, newest first. Membership itself is a cookie from the server.
    var trips: [SavedTrip] { didSet { if !Config.demo { UserDefaults.standard.set(try? JSONEncoder().encode(trips), forKey: "trips") } } }

    init() {
        api = Config.demo ? Demo.api : API(base: Config.base)
        trips = Config.demo ? [] : UserDefaults.standard.data(forKey: "trips").flatMap { try? JSONDecoder().decode([SavedTrip].self, from: $0) } ?? []
    }

    func loadPlaces() async {
        do { places = try await api.places(); loadFailed = false } catch { loadFailed = places.isEmpty }
    }
    func remember(_ trip: Trip) {
        let saved = SavedTrip(code: trip.code, title: trip.title)
        if trips.first(where: { $0.code == trip.code }) != saved { trips = [saved] + trips.filter { $0.code != trip.code } }
    }
    func open(_ url: URL) {
        guard let code = tripCode(from: url.scheme == "zorem" ? "/trip/" + url.lastPathComponent : url.absoluteString) else { return }
        tab = 1; openTrip = code
    }
    func shareURL(_ code: String) -> URL { Config.base.appendingPathComponent("\(copy.language.rawValue)/trip/\(code)") }
    func message(_ error: Error) -> String {
        switch (error as? APIError)?.code {
        case "not_found": copy("הטיול לא נמצא. בדקו את הקישור.", "Trip not found. Check the link.")
        case "join_first": copy("צריך להצטרף לטיול קודם.", "Join the trip first.")
        case "locked": copy("הטיול כבר ננעל.", "This trip is already locked.")
        case "organizer_only": copy("רק מי שפתח את הטיול יכול לנעול.", "Only the organiser can lock.")
        case "not_connected": copy("השירות לא זמין כרגע.", "The service is not available right now.")
        case .some: copy("משהו השתבש. נסו שוב.", "Something went wrong. Try again.")
        case nil: copy("אין חיבור. נסו שוב.", "No connection. Try again.")
        }
    }
}

struct SavedTrip: Codable, Hashable, Identifiable { var code: String; var title: String; var id: String { code } }

@main
struct ZoremApp: App {
    @State private var model = AppModel()
    var body: some Scene {
        WindowGroup {
            let copy = model.copy
            TabView(selection: $model.tab) {
                Tab(copy("לגלות", "Discover"), systemImage: "magnifyingglass", value: 0) { DiscoverView() }
                Tab(copy("טיולים", "Trips"), systemImage: "person.2", value: 1) { TripsView() }
            }
            .environment(model)
            .environment(\.layoutDirection, copy.language == .he ? .rightToLeft : .leftToRight)
            .preferredColorScheme(.dark)
            .tint(Theme.accent)
            .onOpenURL { model.open($0) }
            .task { await model.loadPlaces() }
        }
    }
}
