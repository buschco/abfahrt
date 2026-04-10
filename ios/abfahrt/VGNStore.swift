import SwiftUI
import WidgetKit

@MainActor
class VGNStore: ObservableObject {
  @Published var vgn: VGN = VGN()
  struct FavoritesDepartures {
    var departuresByStopId: [Int: [VGN.Stop.Departure]]
    var time: TimeInterval
  }
  @Published var favorites: Loadable<FavoritesDepartures> = .loading

  private static func fileURL() throws -> URL {
    try FileManager.default.url(
      for: .documentDirectory,
      in: .userDomainMask,
      appropriateFor: nil,
      create: false
    )
    .appendingPathComponent("vgn-v1.data")
  }

  func refreshStations() async throws {
    self.vgn = try await VGN.init(forceFetch: true)
  }

  static func loadFavorites(favorites: [Favorite]) async throws -> FavoritesDepartures {
    let stopIds =
      favorites
      .map { favorite in favorite.stopId }

    let id = stopIds.sorted()
      .map(String.init)
      .joined(separator: "-")
    // we need some check if the file is still new

    let departuresByStopId = try await DiskCache.load(
      key: "favorites",
      mode: [.noCache, .noStore]
    ) {
      return await VGN.loadDeparturesForStops(stopIds: stopIds)
    }

    WidgetCenter.shared.reloadAllTimelines()

    return .init(
      departuresByStopId: departuresByStopId,
      time: TimeInterval()
    )
  }

  func loadFavorites(favorites: [Favorite]) async {
    do {
      let nextFavorites = try await VGNStore.loadFavorites(favorites: favorites)
      self.favorites = .loaded(nextFavorites)
    } catch {
      self.favorites = .failed(MyError.unknown(error))
    }
  }
}
