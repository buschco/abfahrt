//
//  ContentView.swift
//  abfahrt
//
//  Created by Colin Busch on 19.01.25.
//

import SwiftUI

struct FavoriteDeparture: Hashable & Identifiable {
  var favorite: Favorite
  var departure: VGN.Stop.Departure?
  var id: String {
    favorite.id
  }
}

struct FavoritesAndStop: Hashable & Identifiable {
  var id: Int {
    stop.id
  }
  var favorites: [Favorite]
  var stop: VGN.Stop
}

struct ContentView: View {
  @State private var searchText = ""
  @State private var visibleSettings = false
  @State private var visibleStationSelector = false
  @EnvironmentObject private var vgnStore: VGNStore
  @EnvironmentObject private var favoritesStore: FavoritesAppStore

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

        let favoritesAndStopsUnsorted: [FavoritesAndStop] = Dictionary(
          grouping: favoritesStore.favorites
        ) { favorite in
          favorite.stopId
        }.compactMap({ (stopId: Int, favorites: [Favorite]) in

          let stop = vgn.getStop(id: stopId)

          if let stop = stop {
            return FavoritesAndStop(
              favorites: favorites, stop: stop
            )
          } else {
            return nil
          }
        })

        let favoritesAndStops = favoritesAndStopsUnsorted.sorted { a, b in
          a.stop.name.localizedCaseInsensitiveCompare(
            b.stop.name
          ) == .orderedAscending
        }

        HStack {
          if favoritesAndStops.isEmpty {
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
                ForEach(
                  favoritesAndStops, id: \.id
                ) { stopAndFavorites in
                  let stop = stopAndFavorites.stop
                  let favorites = stopAndFavorites.favorites
                  let departuresForThisStop =
                    loadedFavorites.departuresByStopId[stop.id]

                  StopListItem(
                    stop: stop,
                    favoriteDepartures: favorites.map { favorite in
                      FavoriteDeparture(
                        favorite: favorite,
                        departure: departuresForThisStop?.first { departure in
                          departure.id == favorite.departureId
                        }
                      )
                    }

                  )
                }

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
            if !favoritesAndStops.isEmpty {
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
  let favoriteDepartures: [FavoriteDeparture]

  @EnvironmentObject private var favoritesStore: FavoritesAppStore
  @EnvironmentObject private var vgnStore: VGNStore

  var body: some View {
    Section(stop.name) {

      if favoriteDepartures.isEmpty || favoriteDepartures.isEmpty {
        VStack {
          Text("no-upcomming-departures")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
      }

      ForEach(favoriteDepartures, id: \.id) { favoriteDeparture in
        if let departure = favoriteDeparture.departure {
          DepartureWithTimes(
            count: 3,
            departure: departure
          )
        } else {
          VStack {
            Text(
                .departureMissing(
                    departure:
                        favoriteDeparture.id
                )
              )
              .font(.caption)
              .foregroundStyle(.secondary)
          }
        }
      }.onDelete { offsets in
        withAnimation {
          let ids = offsets.map { idx in favoriteDepartures[idx].favorite.id }
          favoritesStore.remove(ids: ids)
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
  return ContentViewPreview().environment(\.locale, .init(identifier: "de"))
}
