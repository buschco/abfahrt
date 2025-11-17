//
//  StationSelector.swift
//  abfahrt
//
//  Created by Colin Busch on 26.10.25.
//

import SwiftData
import SwiftUI

struct StationSelector: View {
  @State private var searchText = ""
  @EnvironmentObject private var vgnStore: VGNStore

  var body: some View {
    NavigationStack {
      List(
        searchResults,
        id: \.id
      ) { stop in
        NavigationLink(stop.name, value: stop)
      }
      .navigationDestination(for: VGN.Stop.self) { stop in
        HStack {
          DepartureSelectorList(stop: stop)
        }
        .navigationTitle(stop.name)
      }
      .navigationTitle("Select a Station")
      .searchable(text: $searchText)
      .refreshable {
        await vgnStore.loadAllStops(noCache: true)
      }
    }
  }

  var searchResults: [VGN.Stop] {
    switch vgnStore.vgn {
    case .failed(_):
      return []
    case .loading:
      return []
    case .loaded(let vgn):
      if searchText.isEmpty {
        return vgn.stops
      }
      return vgn.stops.filter { stop in
        stop.name.lowercased().contains(searchText.lowercased())
      }
    }
  }
}

struct StationSelectorPreview: View {
  @StateObject private var vgnStore = VGNStore()

  var body: some View {
    WithDataPreview(state: $vgnStore.vgn) { vgn in
      StationSelector().environmentObject(vgnStore)
    }
    .task {
      await vgnStore.loadAllStops(noCache: false)
    }
  }
}

#Preview {
  StationSelectorPreview()
}
