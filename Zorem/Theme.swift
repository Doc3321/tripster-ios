import SwiftUI
import ZoremCore

/// The D.A.D design language with Zorem's sky accent.
enum Theme {
    static let accent = Color(red: 0x3D / 255, green: 0x8B / 255, blue: 0xF2 / 255)
    static let surface = Color(red: 0x16 / 255, green: 0x16 / 255, blue: 0x17 / 255)
    static let raised = Color(red: 0x1D / 255, green: 0x1D / 255, blue: 0x1F / 255)
    static let text = Color(red: 0xF5 / 255, green: 0xF5 / 255, blue: 0xF7 / 255)
    static let muted = Color(red: 0xA1 / 255, green: 0xA1 / 255, blue: 0xA6 / 255)
    static let subtle = Color(red: 0x86 / 255, green: 0x86 / 255, blue: 0x8B / 255)
}

/// "Statement. Its turn." in white, then grey.
struct Headline: View {
    let first: String; let second: String
    var body: some View {
        (Text(first + " ").foregroundStyle(Theme.text) + Text(second).foregroundStyle(Theme.subtle))
            .font(.largeTitle.weight(.semibold)).tracking(-0.6)
            .frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
    }
}

struct PillStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        // Black on sky is 6:1; white would be under 4.5:1.
        configuration.label.font(.body.weight(.semibold)).foregroundStyle(.black)
            .padding(.horizontal, 22).frame(minHeight: 44)
            .background(Theme.accent.opacity(enabled ? 1 : 0.4), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct Field: View {
    let label: String; @Binding var text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label).font(.subheadline).foregroundStyle(Theme.muted)
            TextField("", text: $text).padding(12).frame(minHeight: 44)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12)).accessibilityLabel(label)
        }
    }
}

struct Photo: View {
    let url: String?
    var body: some View {
        Color.clear.overlay {
            AsyncImage(url: url.flatMap(URL.init(string:))) { phase in
                if let image = phase.image { image.resizable().scaledToFill() } else { Theme.raised }
            }
        }.clipped().accessibilityHidden(true)
    }
}

/// "From" price with its check date; it is never presented as a live offer.
struct PriceLine: View {
    let price: Price?; let copy: Copy
    var body: some View {
        if let price {
            let unit = switch price.unit { case "person": copy("לאדם", "per person"); case "total": copy("סך הכול", "total"); default: copy("לחדר ללילה", "per room, per night") }
            let amount = price.amount.formatted(.currency(code: price.currency).precision(.fractionLength(0)))
            Text(copy("החל מ-", "From ") + amount + " " + unit).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
        } else {
            Text(copy("מחיר באתר המלון", "Price on the hotel's site")).font(.subheadline).foregroundStyle(Theme.muted)
        }
    }
}
