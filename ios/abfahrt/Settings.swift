//
//  Settings.swift
//  abfahrt
//
//  Created by Colin Busch on 21.12.25.
//

import SwiftUI

enum SortBy: String, Hashable, CaseIterable, Codable, Identifiable {
  var id: String {
    self.rawValue
  }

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

  var body: some View {
    NavigationView {
      Form {

        /*
        Picker("Sort By", selection: $sortBy) {
          ForEach(SortBy.allCases) { sort in
            Text(sort.rawValue).tag(sort)
          }
        }
        */
        Button("clear-cache-button") {
          try? DiskCache.clear(prefix: "all-stops")
        }
          Button("reset-app-button") {
                      showAlert = true
                  }
                  .alert("reset-app-title", isPresented: $showAlert) {
                      Button("cancel", role: .cancel) { }
                      Button("reset-app-button", role: .destructive) {
                          FavoritesAppStore().reset()
                      }
                  } message: {
                      Text("reset-app-body")
                  }
        Text("Abfahrt v\(appVersion) (\(buildNumber)) built with ❤️ in Nürnberg 🏰")
          .font(.footnote)
          .foregroundColor(.gray)

      }.navigationTitle("settings").navigationBarTitleDisplayMode(.large)
    }
  }
}

#Preview {
    Settings()
}
