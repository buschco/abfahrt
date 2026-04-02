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
        let favoriteStops = Dictionary(
          grouping: favoritesStore.favorites
        ) { favorite in
          favorite.stopId
        }.compactMap({ (stopId: Int, favorites: [Favorite]) in
          let stop = vgn.getStop(id: stopId)

          if let stop = stop {
            return (stop, favorites)
          } else {
            return nil
          }
        })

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
                ForEach(favoriteStops, id: \.0.id) { (stop, favorites) in

                  let departures = loadedFavorites.departuresByStopId[stop.id]

                  StopListItem(
                    stop: stop,
                    favorites: favorites,
                    departures: departures?.filter { departure in
                      favorites.first { favorite in
                        favorite.departureId == departure.id
                      } != nil
                    }
                  )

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
  let favorites: [Favorite]
  let departures: [VGN.Stop.Departure]?

  @EnvironmentObject private var vgnStore: VGNStore

  var body: some View {
    Section(stop.name) {
      if let departures = departures {
        if departures.isEmpty || departures.isEmpty {
          VStack {
            Text("No Departures in the next hour")
              .font(.caption)
              .foregroundStyle(.secondary)
          }
        }

        ForEach(departures, id: \.id) { departure in
          DepartureWithTimes(count: 3, departure: departure)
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
    Favorite(
      stopId: 510,
      departureId: "U2-Flughafen"
    )
  ])

  return ContentViewPreview()
}

#Preview {
  return ContentViewPreview()
}
