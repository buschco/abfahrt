import SwiftUI

enum SortBy: String, Hashable, CaseIterable, Codable, Identifiable {
  var id: String { rawValue }

  case Location, Name, Custom
}

var appVersion: String {
  Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "N/A"
}

var buildNumber: String {
  Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "N/A"
}

struct Settings: View {
  @State private var showAlert = false
  @State private var sortBy: SortBy = .Name

  private let vagOpenDataURL = URL(string: "https://opendata.vag.de/")!
  private let ccByURL = URL(string: "https://creativecommons.org/licenses/by/4.0/")!

  var body: some View {
    NavigationView {
      Form {
        Section(
          header: Text("Data Sources"),
          footer: Text("Tip: These services power real-time transit data in the app.")
        ) {
          VStack(alignment: .leading, spacing: 8) {
            Text("This app uses open data from VAG Nürnberg.")
              .font(.subheadline)

            Link("Open Data Portal", destination: vagOpenDataURL)

            Link("Creative Commons Attribution 4.0 License", destination: ccByURL)

            Text("Attribution is provided according to license requirements.")
              .font(.footnote)
              .foregroundColor(.secondary)
          }
          .padding(.vertical, 4)
        }
        Section(header: Text("App")) {
          Button {
            try? DiskCache.clear(prefix: "all-stops")
          } label: {
            Label("Clear cache", systemImage: "trash")
          }

          Button(role: .destructive) {
            showAlert = true
          } label: {
            Label("Reset app", systemImage: "arrow.counterclockwise")
          }
          .alert("Reset App", isPresented: $showAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) {
              FavoritesAppStore().reset()
            }
          } message: {
            Text("This will remove all saved settings and favorites.")
          }
          Text("Abfahrt v\(appVersion) (\(buildNumber)) built with ❤️ in Nürnberg 🏰").font(.footnote)
            .foregroundColor(.gray)
        }

      }
      .navigationTitle("Settings")
      .navigationBarTitleDisplayMode(.large)
    }
  }
}

#Preview {
  Settings()
}
