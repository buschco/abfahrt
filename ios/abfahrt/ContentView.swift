//
//  ContentView.swift
//  abfahrt
//
//  Created by Colin Busch on 19.01.25.
//

import SwiftUI

struct ContentView: View {

  @State private var searchText = ""
  @State private var visibleSettings = false
  @State private var visibleStationSelector = false
  @EnvironmentObject private var vgnStore: VGNStore
  @EnvironmentObject private var favoritesStore: FavoritesAppStore

  private func deleteItems(offsets: IndexSet) {
    withAnimation {
      for index in offsets {
        favoritesStore.remove(at: offsets)

      }
    }
  }

  var body: some View {
    NavigationStack {
      switch vgnStore.vgn {
      case .loading:
        ProgressView("Loading VGN data…")
          .task {
            await vgnStore.loadAllStops(noCache: false)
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
        let favoriteStops = favoritesStore.favorites.compactMap { favorite in
          let stop = vgn.getStop(id: favorite.stopId)
          if let stop = stop {
            return (favorite, stop)
          } else {
            return nil
          }
        }
        HStack {
          if favoriteStops.isEmpty {
            VStack {
              Text("No Favorites")
                .font(.title3)
              Button(action: {
                visibleStationSelector.toggle()
              }) {
                Label("Add a Departure", systemImage: "plus")
              }
              .buttonStyle(.borderedProminent)
            }
          } else {
            switch vgnStore.favorites {
            case .loading:
              ProgressView()
                .task {
                  await vgnStore.loadFavorites(
                    favorites: favoritesStore.favorites
                  )
                }
            case .failed(let error):
              VStack {
                Text(error.localizedDescription)
                  .font(.caption)
                  .foregroundStyle(.secondary)

                Button("Retry") {
                  vgnStore.favorites = .loading
                }
                .buttonStyle(.borderedProminent)
              }
            case .loaded(let loadedFavorites):
              List {
                ForEach(favoriteStops, id: \.1.id) { (favorite, stop) in
                  let stop = vgn.getStop(id: favorite.stopId)
                  let departures = loadedFavorites.departuresByStopId[favorite.stopId]
                  if let stop = stop {
                    StopListItem(
                      stop: stop,
                      favorite: favorite,
                      departures: departures
                    )
                  }
                }.onDelete(perform: deleteItems)
              }.refreshable {
                await vgnStore.loadFavorites(
                  favorites: favoritesStore.favorites
                )
              }
            }
          }
        }
        .searchable(text: $searchText)
        .toolbar {
          ToolbarItem(placement: .topBarTrailing) {
            Button(action: {
              visibleSettings.toggle()
            }) {
              Label("Settings", systemImage: "gear")
            }.sheet(isPresented: $visibleSettings) {
              Settings()
                .environment(\.showingSheet, self.$visibleSettings)
            }
          }
          ToolbarItemGroup(
            placement: .navigationBarTrailing
          ) {
            if !favoriteStops.isEmpty {
              EditButton()
            }

            Button(action: {
              visibleStationSelector.toggle()
            }) {
              Label("Add a Departure", systemImage: "plus")
            }.sheet(isPresented: $visibleStationSelector) {
              StationSelector()
                .environment(\.showingSheet, self.$visibleStationSelector)
            }
          }
        }
      }
    }
  }
}

struct StopListItem: View {
  let stop: VGN.Stop
  let favorite: FavoriteV2
  let departures: [VGN.Stop.Departure]?
  @EnvironmentObject private var vgnStore: VGNStore

  var body: some View {
    Section(stop.name) {

      let favoriteDepartures =
        departures?.filter { departure in
          return favorite.departureIds.contains(departure.id)
        }

      if let favoriteDepartures = favoriteDepartures {
        if favoriteDepartures.isEmpty {
          VStack {
            Text("No Departures in the next hour")
              .font(.caption)
              .foregroundStyle(.secondary)
          }
        }

        ForEach(favoriteDepartures, id: \.id) { departureWithTimes in
          DepartureWithTimes(count: 3, departure: departureWithTimes)
        }
      } else {
        VStack {
          Text("Failed to load departures for this stop")
          Button("Retry") {
            //vgnStore.loadDeparturesForStops(stops: [stop])
          }
          .buttonStyle(.borderedProminent)
        }

      }

    }
  }
}

struct ContentViewPreview: View {
  @StateObject private var vgnStore = VGNStore()
  @StateObject private var favoritesStore = FavoritesAppStore()

  var body: some View {
    ContentView()
      .environmentObject(vgnStore)
      .environmentObject(favoritesStore)
  }
}

#Preview {
  FavoritesBaseStore.shared.save([
    FavoriteV2(
      stopId: 510,
      departureIds: ["U2-Flughafen"]
    )
  ])

  return ContentViewPreview()
}

#Preview {
  return ContentViewPreview()
}
