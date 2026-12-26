# Zorem for iOS

SwiftUI app for the Zorem trips site: browse the catalogue, open a group trip, vote on dates, destination and stay.
Booking and payment continue on the site.

- `Core/`: models and API client, no UI. `swift test` runs on Linux and macOS.
- `Zorem/`: the app. `-demo` runs it on built-in sample data, with no server.
- Needs `GET /api/catalog` and `/api/catalog/{slug}` on the site (tripster branch `feature/ios-catalog-api`).
- The site address is the `ZOREM_HOST` build setting. Build: `brew install xcodegen && xcodegen generate`.
