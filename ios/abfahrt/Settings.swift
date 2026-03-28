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

struct Settings: View {

  @State private var sortBy: SortBy = .Name

  var body: some View {
    NavigationView {
      Form {

        Picker("Sort By", selection: $sortBy) {
          ForEach(SortBy.allCases) { sort in
            Text(sort.rawValue).tag(sort)
          }
        }
        
          Button("Clear Cache") {
              try? DiskCache.clear(prefix: "all-stops")
          }

      }.navigationTitle("Settings").navigationBarTitleDisplayMode(.large)
    }
  }
}

#Preview {
  Settings()
}
