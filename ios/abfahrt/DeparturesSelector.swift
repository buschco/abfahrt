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
  @State private var searchText = ""
  @State private var departures: Loadable<[VGN.Stop.Departure]> = .loading
  @State private var selectedDepartures = Set<String>()
  @State private var productFilter: ProductFilter = .All
  @Environment(\.showingSheet) var showingSheet
  @EnvironmentObject private var vgnStore: VGNStore
  @EnvironmentObject private var favortiesStore: FavoritesAppStore

  var body: some View {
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

      switch departures {
      case .loading:
        Spacer()
        ProgressView("Loading Trips…")
          .task {
            do {
              let nextDepartures = try await stop.loadDepartures()
              departures = .loaded(nextDepartures)
            } catch {
              departures = .failed(.unknown(error))
            }
          }
        Spacer()
      case .loaded(let departures):
        let departuresByProductFilter = Dictionary(
          grouping: departures,
          by: {
            departure in
            return ProductFilter.fromProduct(
              product: departure.product
            )
          }
        )
        let usedDeparturesList =
          if productFilter == .All {
            departures
          } else { departuresByProductFilter[productFilter] ?? [] }

        List(
          usedDeparturesList.filter { departure in
            if searchText.isEmpty { return true }

            return departure.name.lowercased()
              .contains(searchText.lowercased())
              || departure.product.rawValue.lowercased()
                .contains(searchText.lowercased())
          },
          id: \.id,
          selection: $selectedDepartures
        ) { departure in
          DepartureWithTimes(count: 3, departure: departure)
        }

      case .failed(let error):
        VStack {
          Text("Failed to load trips")
          Text(error.localizedDescription)
            .font(.caption)
            .foregroundStyle(.secondary)
          Button("Retry") {
            departures = .loading
          }
          .buttonStyle(.borderedProminent)
        }
      }

    }
    .searchable(text: $searchText)
    .navigationTitle("Select Trips")
    .toolbar {
      ToolbarItemGroup(placement: .navigationBarTrailing) {
        Button("Done") {
          favortiesStore.add(
            selectedDepartures.map { selectedDepartureId in
              Favorite(
                stopId: stop.id,
                departureId: selectedDepartureId
              )
            }
          )

          if let showingSheet = showingSheet {
            showingSheet.wrappedValue = false
          }

          vgnStore.favorites = .loading

        }
      }
    }
    #if os(iOS)
      .environment(\.editMode, .constant(.active))
    #endif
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
