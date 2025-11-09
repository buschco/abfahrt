import SwiftData
import SwiftUI

struct DepartureSelectorList: View {
  let stop: VGN.Stop
  @Environment(\.modelContext) private var context
  @State private var searchText = ""
  @State private var departures: [VGN.Stop.Departure] = []
  @State private var selectedDepartures = Set<String>()
  @Environment(\.showingSheet) var showingSheet
  @Query private var favorites: [FavoriteV1]

  var body: some View {
    VStack(alignment: .center, spacing: 6) {
      List(
        departures.filter { departure in
          if searchText.isEmpty { return true }
          return departure.name.lowercased()
            .contains(searchText.lowercased())
            || departure.direction.lowercased()
              .contains(searchText.lowercased())
            || departure.product.rawValue.lowercased()
              .contains(searchText.lowercased())
        },
        id: \.id,
        selection: $selectedDepartures
      ) { departure in
        VStack(alignment: .leading) {
          HStack {
            Image(systemName: departure.product.toSFSymbol())
            Text(departure.name)
            Text("to \(departure.direction)")
          }
          .font(.headline)
          ForEach(departure.times.prefix(3)) { time in
            VStack(alignment: .leading) {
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
    .safeAreaInset(edge: .bottom, spacing: 0) {
      Button("Add to your Favorites") {
        let existingFavoriteStop = favorites.first(where: { favorite in
          favorite.stopId == stop.id
        })
        if let existingFavoriteStop = existingFavoriteStop {
          try! context.transaction {
            context.delete(existingFavoriteStop)
            context.insert(
              FavoriteV1(
                stopId: stop.id,
                departureIds: selectedDepartures.union(existingFavoriteStop.departureIds)
              )
            )
          }
        } else {
          context.insert(
            FavoriteV1(
              stopId: stop.id,
              departureIds: selectedDepartures
            )
          )
        }
        try! context.save()
        if let showingSheet = showingSheet {
          showingSheet.wrappedValue = false
        }
      }
      .controlSize(.large)
      .buttonStyle(.borderedProminent)
    }
    .searchable(text: $searchText)
    .navigationTitle("Select Trips")
    #if os(iOS)
      .environment(\.editMode, .constant(.active))
    #endif
    .onAppear {
      Task {
        do {
          departures = try await stop.loadDepartures()
        } catch {
          fatalError(error.localizedDescription)
        }
      }
    }
  }
}

struct DepartureSelectorPreview: View {
  @StateObject private var vgnStore = VGNStore()

  var body: some View {
    WithDataPreview(state: $vgnStore.vgn) { vgn in
      DepartureSelectorList(stop: vgn.stops.first!)

    }
    .task {
      await vgnStore.loadAllStops()
    }
  }
}

#Preview {
  NavigationStack {
    DepartureSelectorPreview()
  }
}
