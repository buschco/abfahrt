import SwiftData
import SwiftUI

enum ProductFilter: String, CaseIterable, Hashable, Codable, Identifiable {
  var id: String {
    self.rawValue
  }
  case All, Bus, Bahn, Tram, Subway
  func toString() -> String {
    switch self {
    case .All: return "All"
    case .Bus: return "Bus"
    case .Bahn: return "Bahn"
    case .Tram: return "Tram"
    case .Subway: return "Subway"
    }
  }
  static func fromProduct(product: VGN.Product) -> Self {
    switch product {
    case .Bus: return .Bus
    case .SBahn, .RBahn: return .Bus
    case .Tram: return .Tram
    case .Subway: return .Subway
    }
  }
}

struct DepartureSelectorList: View {
  let stop: VGN.Stop
  @Environment(\.modelContext) private var context
  @State private var searchText = ""
  @State private var departures: [VGN.Stop.Departure] = []
  @State private var selectedDepartures = Set<String>()
  @State private var productFilter: ProductFilter = .All
  @Environment(\.showingSheet) var showingSheet
  @Query private var favorites: [FavoriteV1]

  var body: some View {
    let departuresByProductFilter = Dictionary(
      grouping: departures,
      by: {
        departure in
        return ProductFilter.fromProduct(product: departure.product)
      }
    )

    let usedDeparturesList =
      if productFilter == .All {
        departures
      } else { departuresByProductFilter[productFilter] ?? [] }

    VStack(alignment: .center, spacing: 6) {
      Picker("Filter for Product", selection: $productFilter) {
        ForEach(
          ProductFilter.allCases
        ) {
          productFilter in
          Text(
            productFilter.toString()
          ).tag(productFilter)
        }
      }
      .pickerStyle(.segmented)
      .padding()

      List(
        usedDeparturesList.filter { departure in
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
    .searchable(text: $searchText)
    .navigationTitle("Select Trips")
    .toolbar {
      ToolbarItemGroup(placement: .navigationBarTrailing) {
        Button("Done") {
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
      }
    }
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
      await vgnStore.loadAllStops(noCache: false)
    }
  }
}

#Preview {
  NavigationStack {
    DepartureSelectorPreview()
  }
}
