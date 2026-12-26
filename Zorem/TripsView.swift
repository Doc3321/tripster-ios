import SwiftUI
import ZoremCore

struct TripsView: View {
    @Environment(AppModel.self) private var model
    @State private var path: [String] = []
    @State private var creating = false
    @State private var link = ""
    @State private var badLink = false

    var body: some View {
        let copy = model.copy
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Headline(first: copy("מחליטים ביחד.", "Decide together."), second: copy("תאריך, יעד, לינה.", "Dates, place, stay."))
                    Button(copy("טיול חדש", "New trip")) { creating = true }.buttonStyle(PillStyle()).accessibilityIdentifier("trips.new")
                    if !model.trips.isEmpty {
                        VStack(spacing: 12) {
                            ForEach(model.trips) { trip in
                                NavigationLink(value: trip.code) {
                                    HStack { Text(trip.title).font(.title3.weight(.semibold)).foregroundStyle(Theme.text); Spacer(); Image(systemName: "chevron.forward").foregroundStyle(Theme.subtle) }
                                        .padding(24).background(Theme.surface, in: RoundedRectangle(cornerRadius: 28))
                                }
                                .contextMenu { Button(copy("להסיר מהרשימה", "Remove from list"), role: .destructive) { model.trips.removeAll { $0 == trip } } }
                            }
                        }
                    }
                    Field(label: copy("קיבלתם קישור? הדביקו אותו כאן", "Got a link? Paste it here"), text: $link)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    if badLink { Text(copy("זה לא קישור לטיול.", "That is not a trip link.")).foregroundStyle(Theme.muted) }
                    Button(copy("לפתוח את הטיול", "Open the trip")) {
                        if let code = tripCode(from: link) { badLink = false; link = ""; path = [code] } else { badLink = true }
                    }.disabled(link.isEmpty)
                }.padding(24)
            }
            .background(.black).toolbarTitleDisplayMode(.inline).navigationTitle(copy("טיולים", "Trips"))
            .navigationDestination(for: String.self) { TripRoom(code: $0) }
            .sheet(isPresented: $creating) { NewTrip { path = [$0] } }
            .onChange(of: model.openTrip, initial: true) { _, code in if let code { path = [code]; model.openTrip = nil } }
        }
    }
}

struct NewTrip: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let done: (String) -> Void
    @State private var title = ""
    @AppStorage("name") private var name = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        let copy = model.copy
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Headline(first: copy("טיול חדש.", "New trip."), second: copy("בלי הרשמה.", "No sign-up."))
                Field(label: copy("שם הטיול", "Trip name"), text: $title)
                Field(label: copy("השם שלך", "Your name"), text: $name)
                if let error { Text(error).foregroundStyle(Theme.muted) }
                Button(copy("ליצור את הטיול", "Create the trip")) { Task { await create() } }.buttonStyle(PillStyle())
                    .disabled(busy || title.trimmed.isEmpty || name.trimmed.count < 2).accessibilityIdentifier("trip.create")
            }.padding(24).padding(.top, 24)
        }.background(.black)
    }
    private func create() async {
        busy = true; defer { busy = false }
        do {
            let code = try await model.api.createTrip(title: String(title.trimmed.prefix(80)), name: String(name.trimmed.prefix(40)), cover: "lake")
            model.trips.insert(SavedTrip(code: code, title: title.trimmed), at: 0)
            dismiss(); done(code)
        } catch { self.error = model.message(error) }
    }
}

struct TripRoom: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var phase
    let code: String
    @State private var trip: Trip?
    @State private var error: String?
    @State private var draft = ""
    @State private var busy = false
    @State private var confirmingLock = false
    @AppStorage("name") private var name = ""

    var body: some View {
        let copy = model.copy
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if let trip {
                    Headline(first: isolate(trip.title) + ".", second: prompt(trip.stage))
                    Text(trip.members.map { isolate($0.name) }.joined(separator: ", ")).foregroundStyle(Theme.muted)
                    ShareLink(item: model.shareURL(code)) { Text(copy("להזמין חברים", "Invite friends")) }.buttonStyle(PillStyle())
                    ForEach(Stage.allCases.filter { $0 != .decided && past($0, trip.stage) }, id: \.self) { stage in
                        LabeledContent(label(stage), value: trip.leader(for: stage)?.label ?? copy("לא הוחלט", "Not decided"))
                            .padding(20).background(Theme.surface, in: RoundedRectangle(cornerRadius: 18))
                    }
                    if trip.stage == .decided { decided(trip) } else if trip.me == nil { join } else { vote(trip) }
                } else if error == nil { ProgressView().frame(maxWidth: .infinity).padding(64) }
                if let error { Text(error).foregroundStyle(Theme.muted) }
            }.padding(24)
        }
        .background(.black).toolbarTitleDisplayMode(.inline)
        // Live while the screen is open, like the web page.
        .task(id: phase) { while phase == .active && !Task.isCancelled { await load(); try? await Task.sleep(for: .seconds(6)) } }
    }

    private var join: some View {
        VStack(alignment: .leading, spacing: 20) {
            Field(label: model.copy("השם שלך", "Your name"), text: $name)
            Button(model.copy("להצטרף ולהצביע", "Join and vote")) { run { try await model.api.join(code, name: String(name.trimmed.prefix(40))) } }
                .buttonStyle(PillStyle()).disabled(busy || name.trimmed.count < 2)
        }
    }

    @ViewBuilder private func vote(_ trip: Trip) -> some View {
        let copy = model.copy; let options = trip.options(for: trip.stage)
        if options.isEmpty { Text(copy("עדיין אין הצעות. תהיו הראשונים.", "No suggestions yet. Be the first.")).foregroundStyle(Theme.muted) }
        ForEach(options) { option in
            Button { run { try await model.api.vote(code, option: option.id) } } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(option.label).font(.title3.weight(.semibold)).foregroundStyle(Theme.text).multilineTextAlignment(.leading)
                        Text(copy("\(option.voteCount) מתוך \(trip.members.count) הצביעו", "\(option.voteCount) of \(trip.members.count) voted")).font(.subheadline).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    Image(systemName: option.mine ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(option.mine ? Theme.accent : Theme.subtle)
                }.padding(24).background(Theme.surface, in: RoundedRectangle(cornerRadius: 28))
            }.buttonStyle(.plain).disabled(busy).accessibilityAddTraits(option.mine ? .isSelected : [])
        }
        Field(label: copy("הצעה חדשה", "New suggestion"), text: $draft)
        Button(copy("להוסיף הצעה", "Add suggestion")) {
            let text = String(draft.trimmed.prefix(120)); let kind = trip.stage.optionKind ?? ""
            run { try await model.api.suggest(code, kind: kind, label: text); draft = "" }
        }.disabled(busy || draft.trimmed.isEmpty)
        if trip.me?.isOrganizer == true {
            Button(copy("לנעול ולהמשיך", "Lock and continue")) { confirmingLock = true }.disabled(busy || trip.leader(for: trip.stage) == nil)
                .confirmationDialog(copy("לנעול על \(isolate(trip.leader(for: trip.stage)?.label ?? ""))? אי אפשר לחזור אחורה.", "Lock in \(isolate(trip.leader(for: trip.stage)?.label ?? ""))? You can't go back."), isPresented: $confirmingLock, titleVisibility: .visible) {
                    Button(copy("לנעול", "Lock")) { run { try await model.api.lock(code) } }
                }
        }
    }

    @ViewBuilder private func decided(_ trip: Trip) -> some View {
        if let slug = trip.leader(for: .stay)?.meta?.hotelSlug {
            Link(model.copy("להמשיך להזמנה", "Continue to booking"), destination: model.webURL("/book/\(slug)")).buttonStyle(PillStyle())
        }
    }

    private func past(_ a: Stage, _ b: Stage) -> Bool { Stage.allCases.firstIndex(of: a)! < Stage.allCases.firstIndex(of: b)! }
    private func label(_ s: Stage) -> String {
        switch s { case .dates: model.copy("תאריכים", "Dates"); case .destination: model.copy("יעד", "Destination"); case .stay: model.copy("לינה", "Stay"); case .decided: model.copy("הוחלט", "Decided") }
    }
    private func prompt(_ s: Stage) -> String {
        switch s { case .dates: model.copy("מתי נוח לכם?", "Which dates work?"); case .destination: model.copy("לאן נוסעים?", "Where to?"); case .stay: model.copy("איפה ישנים?", "Where do we stay?"); case .decided: model.copy("הקבוצה החליטה.", "The group decided.") }
    }
    private func load() async {
        do { let t = try await model.api.trip(code); trip = t; error = nil; if t.me != nil { model.remember(t) } }
        catch is CancellationError {} catch { if (error as? URLError)?.code != .cancelled { self.error = model.message(error) } }
    }
    private func run(_ action: @escaping @MainActor () async throws -> Void) {
        busy = true
        Task { defer { busy = false }; do { try await action(); await load() } catch { self.error = model.message(error) } }
    }
}

extension String { var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) } }
