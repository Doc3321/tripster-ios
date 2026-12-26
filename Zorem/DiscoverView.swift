import SwiftUI
import MapKit
import ZoremCore

struct DiscoverView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var abroad: Bool?

    var body: some View {
        let copy = model.copy
        let found = search(model.places, query: query, abroad: abroad)
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    Headline(first: copy("לאן נוסעים.", "Where to."), second: copy("החברים כבר מחכים.", "Your friends are waiting."))
                    Picker(copy("אזור", "Area"), selection: $abroad) {
                        Text(copy("הכול", "All")).tag(Bool?.none)
                        Text(copy("ישראל", "Israel")).tag(Bool?.some(false))
                        Text(copy("חו״ל", "Abroad")).tag(Bool?.some(true))
                    }.pickerStyle(.segmented)
                    if model.loadFailed {
                        ContentUnavailableView {
                            Text(copy("לא הצלחנו לטעון.", "Could not load."))
                        } actions: { Button(copy("לנסות שוב", "Try again")) { Task { await model.loadPlaces() } }.buttonStyle(PillStyle()) }
                    } else if model.places.isEmpty {
                        ProgressView().frame(maxWidth: .infinity).padding(64)
                    } else if found.isEmpty {
                        ContentUnavailableView(copy("אין תוצאות.", "No results."), systemImage: "magnifyingglass")
                    }
                    ForEach(found) { place in
                        NavigationLink(value: place) { PlaceTile(place: place, copy: copy) }.buttonStyle(.plain)
                            .accessibilityIdentifier("place.\(place.slug)")
                    }
                }.padding(24)
            }
            .background(.black)
            .searchable(text: $query, prompt: copy("עיר או מלון", "City or hotel"))
            .refreshable { await model.loadPlaces() }
            .navigationDestination(for: Place.self) { PlaceView(place: $0) }
            .toolbarTitleDisplayMode(.inline).navigationTitle("Zorem")
        }
    }
}

struct PlaceTile: View {
    let place: Place; let copy: Copy
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Photo(url: place.image).frame(height: 200)
            VStack(alignment: .leading, spacing: 4) {
                Text(place.title.text(copy.language)).font(.title2.weight(.semibold)).foregroundStyle(Theme.text)
                Text(place.place.text(copy.language)).foregroundStyle(Theme.muted)
                PriceLine(price: place.price, copy: copy).padding(.top, 8)
            }.padding(24)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface).clipShape(RoundedRectangle(cornerRadius: 28))
        .accessibilityElement(children: .combine)
    }
}

struct PlaceView: View {
    @Environment(AppModel.self) private var model
    let place: Place
    @State private var detail: PlaceDetail?
    @State private var failed = false
    @State private var choosingTrip = false
    @State private var notice: String?

    var body: some View {
        let copy = model.copy; let lang = copy.language
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                TabView {
                    ForEach(detail?.images ?? [place.image].compactMap { $0 }, id: \.self) { Photo(url: $0) }
                }.tabViewStyle(.page).frame(height: 320)
                VStack(alignment: .leading, spacing: 24) {
                    Headline(first: place.title.text(lang), second: place.place.text(lang))
                    VStack(alignment: .leading, spacing: 4) {
                        PriceLine(price: place.price, copy: copy)
                        if let p = place.price {
                            Text(copy("נבדק ב-\(p.checkedAt.prefix(10)). המחיר הסופי נקבע באתר הספק.", "Checked on \(p.checkedAt.prefix(10)). The supplier sets the final price.")).font(.footnote).foregroundStyle(Theme.subtle)
                        }
                    }
                    HStack(spacing: 20) {
                        if let detail {
                            Link(copy("לפרטים והזמנה", "Details and booking"), destination: model.webURL(detail.webPath)).buttonStyle(PillStyle())
                        }
                        Button(copy("להציע לקבוצה", "Suggest to a group")) { choosingTrip = true }.disabled(model.trips.isEmpty)
                    }
                    if let notice { Text(notice).foregroundStyle(Theme.muted) }
                    if let detail {
                        if let summary = detail.summary ?? detail.description { Text(summary.text(lang)).foregroundStyle(Theme.muted) }
                        if detail.guardianConsent {
                            Text(copy("מתחת לגיל 18 נדרש אישור הורה.", "Under 18s need a parent's consent.")).foregroundStyle(Theme.text)
                        }
                        section(copy("מה כלול.", "What's included."), detail.includes.map { $0.text(lang) })
                        section(copy("במלון.", "At the hotel."), detail.amenities)
                        section(copy("חדרים.", "Rooms."), detail.rooms)
                        if let c = detail.coords {
                            let at = CLLocationCoordinate2D(latitude: c.lat, longitude: c.lng)
                            Map(initialPosition: .region(MKCoordinateRegion(center: at, latitudinalMeters: 2500, longitudinalMeters: 2500)), interactionModes: []) {
                                Marker(place.title.text(lang), coordinate: at)
                            }.frame(height: 220).clipShape(RoundedRectangle(cornerRadius: 18))
                        }
                    } else if failed {
                        Button(copy("הפרטים לא נטענו. לנסות שוב", "Details did not load. Try again")) { Task { await load() } }
                    } else { ProgressView().frame(maxWidth: .infinity) }
                }.padding(.horizontal, 24)
            }.padding(.bottom, 64)
        }
        .background(.black).toolbarTitleDisplayMode(.inline)
        .task { await load() }
        .confirmationDialog(copy("לאיזה טיול?", "Which trip?"), isPresented: $choosingTrip, titleVisibility: .visible) {
            ForEach(model.trips) { trip in Button(trip.title) { Task { await suggest(to: trip) } } }
        }
    }

    @ViewBuilder private func section(_ title: String, _ items: [String]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                ForEach(Array(items.enumerated()), id: \.offset) { Text($1).foregroundStyle(Theme.muted) }
            }
        }
    }
    private func load() async {
        do { detail = try await model.api.place(place.slug); failed = false } catch { failed = true }
    }
    private func suggest(to trip: SavedTrip) async {
        do {
            try await model.api.suggest(trip.code, kind: "STAY", label: String(place.title.text(model.copy.language).prefix(120)), hotelSlug: detail?.hotelSlug)
            notice = model.copy("נוסף להצבעה על הלינה.", "Added to the stay vote.")
        } catch { notice = model.message(error) }
    }
}

extension AppModel {
    func webURL(_ path: String) -> URL { Config.base.appendingPathComponent(copy.language.rawValue + path) }
}
