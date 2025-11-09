//
//  ContentView.swift
//  abfahrt
//
//  Created by Colin Busch on 19.01.25.
//

import SwiftData
import SwiftUI

struct ContentView: View {
  @State private var visibleStationSelector = false
  @EnvironmentObject private var vgnStore: VGNStore
  @Query private var favorites: [FavoriteV1]

  var body: some View {
    switch vgnStore.vgn {
    case .loading:
      ProgressView("Loading vgn data…")
        .task {
          await vgnStore.loadAllStops()
        }
    case .failed(let error):
      VStack {
        Text(error.localizedDescription)
          .font(.caption)
          .foregroundStyle(.secondary)
        Button("Retry") {
          vgnStore.vgn = .loading
        }
        .buttonStyle(.borderedProminent)
      }
    case .loaded(let vgn):
      let favoriteStops = favorites.compactMap { favorite in
        let stop = vgn.getStop(id: favorite.stopId)
        if let stop = stop {
          return (favorite, stop)
        } else {
          return nil
        }
      }
      List(favoriteStops, id: \.1.id) { (favorite, stop) in

        let stop = vgn.getStop(id: favorite.stopId)
        if let stop = stop {
          StopListItem(stop: stop, favorite: favorite)
        }
      }.task {
        await vgnStore.loadDeparturesForStops(
          stops: favoriteStops.map { (_, stop) in stop }
        )
      }
      Button(action: {
        visibleStationSelector.toggle()
      }) {
        Label("Add a Departure", systemImage: "plus")
      }.sheet(isPresented: $visibleStationSelector) {
        StationSelector()
      }
    }

  }
}

struct StopListItem: View {
  let stop: VGN.Stop
  let favorite: FavoriteV1
  @EnvironmentObject private var vgnStore: VGNStore

  var body: some View {
    Section(stop.name) {
      let departures = vgnStore.departures[stop.id]

      if let departures = departures {
        switch departures {
        case .loading:
          ProgressView("Loading VGN data…")
        case .loaded(let departures):

          ForEach(departures) { departure in
            if favorite.departureIds.contains(departure.id) {
              VStack(alignment: .leading, spacing: 6) {
                HStack {
                  Image(systemName: departure.product.toSFSymbol())
                  Text(departure.name)
                  Text("to \(departure.direction)")
                }
                VStack(alignment: .leading, spacing: 2) {
                  ForEach(departure.times.prefix(3)) { time in
                    VStack(alignment: .leading, spacing: 2) {
                      Text(
                        formatter.localizedString(
                          for: time.time, relativeTo: Date()
                        )
                      )
                    }
                  }
                }
              }
            }
          }
        case .failed(let error):
          VStack {
            Text(error.localizedDescription)
              .font(.caption)
              .foregroundStyle(.secondary)
            Button("Retry") {
              //           vgnStore.vgn = .loading
            }
            .buttonStyle(.borderedProminent)
          }
        }

      } else {

        Text("Loading never started")
      }
    }
  }
}

struct ContentViewPreview: View {
  @StateObject private var vgnStore = VGNStore()

  var body: some View {
    ContentView()
      .environmentObject(vgnStore)
  }
}

#Preview {
  let container = createSharedModelContainer()

  let hauptbahnhof = FavoriteV1(
    stopId: 510,
    departureIds: ["U2-Flughafen"]
  )
  container.mainContext.insert(
    hauptbahnhof
  )

  return ContentViewPreview()
    .modelContainer(container)
}
