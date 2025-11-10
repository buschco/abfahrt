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
        .toolbar {
          ToolbarItemGroup(placement: .navigationBarTrailing) {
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

          let favoriteDepartures = departures.filter { departure in
            return favorite.departureIds.contains(departure.id)
          }
          if favoriteDepartures.isEmpty {
            VStack {
              Text("No Departures to display")
                .font(.caption)
                .foregroundStyle(.secondary)
              Button("Delete") {
                context.delete(favorite)
              }
              .buttonStyle(.borderedProminent)
            }
          }
          ForEach(favoriteDepartures) { departure in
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
