//
//  StationSelector.swift
//  abfahrt
//
//  Created by Colin Busch on 26.10.25.
//

import SwiftUI

struct StationSelector: View {
  @State private var refreshing: Loadable<Date> =
    .loaded(Date())
  var showErrorAlert: Binding<Bool> {
    Binding(
      get: {
        if case .failed(_) = refreshing {
          return true
        }
        return false
      },
      set: { _ in
        refreshing = .loaded(Date())
      }
    )
  }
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
      .alert(
        "refresh-station-error",
        isPresented: showErrorAlert,
        actions: {
          Button("OK", role: .cancel) {}
        },
        message: {
          if case .failed(let err) = refreshing {
            Text(err.localizedDescription)
          } else {
            Text("unknown-error")
          }
        }
      )
      .overlay {
        if case .loading = refreshing {
          ProgressView()
        }
      }
      .refreshable {
        do {
          refreshing = .loading
          try await vgnStore.refreshStations()
          refreshing = .loaded(Date())
        } catch {
          refreshing = .failed(
            .runtimeError(
              error.localizedDescription
            )
          )
        }

      }
    }
  }

  var searchResults: [VGN.Stop] {
    if searchText.isEmpty {
      return vgnStore.vgn.stops
    }
    return vgnStore.vgn.stops.filter { stop in
      stop.name.lowercased().contains(searchText.lowercased())
    }
  }
}

struct StationSelectorPreview: View {
  @StateObject private var vgnStore = VGNStore()

  var body: some View {
    StationSelector().environmentObject(vgnStore)
  }
}

#Preview {
  StationSelectorPreview()
}
