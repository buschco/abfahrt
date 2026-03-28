import CryptoKit
import SwiftUI
import WidgetKit

@MainActor
class VGNStore: ObservableObject {
  @Published var vgn: Loadable<VGN> = .loading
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

  func loadAllStops(noCache: Bool) async {
    do {
      self.vgn = .loading

      let mode: [DiskCache.CacheMode]? = if noCache { [.noCache] } else { nil }

      let nextStations = try await DiskCache.load(
        key: "all-stops",
        mode: mode
      ) {
        return try await VGN.loadStations(noCache: noCache)
      }

      self.vgn = .loaded(nextStations)
    } catch {
      self.vgn = .failed(MyError.unknown(error))
    }
  }

  static func loadFavorites(favorites: [FavoriteV2]) async throws -> FavoritesDepartures {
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

  func loadFavorites(favorites: [FavoriteV2]) async {
    do {
      let nextFavorites = try await VGNStore.loadFavorites(favorites: favorites)
      self.favorites = .loaded(nextFavorites)
    } catch {
      self.favorites = .failed(MyError.unknown(error))
    }
  }
}
