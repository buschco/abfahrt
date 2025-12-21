//
//  ContentView.swift
//  abfahrt
//
//  Created by Colin Busch on 19.01.25.
//

import SwiftData
import SwiftUI

struct ContentView: View {

  @State private var searchText = ""
  @State private var visibleSettings = false
  @State private var visibleStationSelector = false
  @EnvironmentObject private var vgnStore: VGNStore
  @Query private var favorites: [FavoriteV1]
  @Environment(\.modelContext) private var context

  private func deleteItems(offsets: IndexSet) {
    withAnimation {
      for index in offsets {
        context.delete(favorites[index])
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
        let favoriteStops = favorites.compactMap { favorite in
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
            switch vgnStore.departures {
            case .loading:
              ProgressView()
                .task {
                  await vgnStore.loadDeparturesForStops(
                    stops: favoriteStops.map { (favorite, stop) in stop }
                  )
                }
            case .failed(let error):
              VStack {
                Text(error.localizedDescription)
                  .font(.caption)
                  .foregroundStyle(.secondary)

                Button("Retry") {
                  vgnStore.departures = .loading
                }
                .buttonStyle(.borderedProminent)
              }
            case .loaded(let departures):
              List {
                ForEach(favoriteStops, id: \.1.id) { (favorite, stop) in
                  let stop = vgn.getStop(id: favorite.stopId)
                  let departures = departures[favorite.stopId]
                  if let stop = stop {
                    StopListItem(
                      stop: stop,
                      favorite: favorite,
                      departures: departures
                    )
                  }
                }.onDelete(perform: deleteItems)
              }.refreshable {
                let favorites = try? context.fetch(FetchDescriptor<FavoriteV1>())
                if let favorites = favorites {
                  await vgnStore.loadDeparturesForStops(
                    stops: favorites.compactMap { favorite in vgn.getStop(id: favorite.stopId) }
                  )
                }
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
  let favorite: FavoriteV1
  let departures: Loadable<[VGN.Stop.Departure]>?
  @EnvironmentObject private var vgnStore: VGNStore
  @Environment(\.modelContext) private var context

  var body: some View {
    Section(stop.name) {
      if let departures = departures {
        switch departures {
        case .loading:
          ProgressView("Loading VGN data…").task {
            await vgnStore.loadDeparturesForStops(
              stops: [stop]
            )
          }
        case .loaded(let departures):
          let favoriteDeparturesSameDirectionDuplicated = departures.filter { departure in
            return favorite.departureIds.contains(departure.id)
          }

          if favoriteDeparturesSameDirectionDuplicated.isEmpty {
            VStack {
              Text("No Departures in the next hour")
                .font(.caption)
                .foregroundStyle(.secondary)
            }
          }

          let favoriteLines = Dictionary(
            grouping: favoriteDeparturesSameDirectionDuplicated,
            by: {
              departure in
              return "\(departure.name)-\(departure.directionType)"
            }
          )

          ForEach(favoriteLines.keys.sorted(), id: \.self) { lineIdAndDirection in
            if let departures = favoriteLines[lineIdAndDirection] {
              VStack(alignment: .leading, spacing: 6) {
                HStack {
                  Image(systemName: departures[0].product.toSFSymbol())
                  Text(departures[0].name)
                  Text(
                    "to \(departures.map { departure in departure.direction}.joined(separator: "/"))"
                  )
                }
                VStack(alignment: .leading, spacing: 2) {
                  let joinedTimes = departures.flatMap { departure in
                    return departure.times.map { time in
                      return (
                        "\(departure.direction)-\(time.time)",
                        departure.direction,
                        time
                      )
                    }
                  }.sorted { a, b in return b.2.time > a.2.time }.prefix(3)

                  let showDirectionPostfix =
                    Set(
                      joinedTimes.map {
                        tripple in tripple.1
                      }
                    ).count > 1

                  ForEach(joinedTimes, id: \.0) { (id, direction, time) in
                    let timeStr = formatter.localizedString(for: time.time, relativeTo: Date())
                    VStack(alignment: .leading, spacing: 2) {
                      if showDirectionPostfix {
                        Text(
                          "\(timeStr) (\(direction))"
                        )
                      } else {
                        Text(timeStr)
                      }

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
              //vgnStore.loadDeparturesForStops(stops: [stop])
            }
            .buttonStyle(.borderedProminent)
          }
        }
      } else {
        ProgressView().task {
          await vgnStore.loadDeparturesForStops(
            stops: [stop]
          )
        }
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

#Preview {
  let container = createSharedModelContainer()

  return ContentViewPreview()
    .modelContainer(container)
}
