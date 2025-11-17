import SwiftUI

@MainActor
class VGNStore: ObservableObject {
  @Published var vgn: Loadable<VGN> = .loading
  @Published var departures: Loadable<[Int: Loadable<[VGN.Stop.Departure]>]> = .loading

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
        return try await VGN.loadStations()
      }

      self.vgn = .loaded(nextStations)
    } catch {
      self.vgn = .failed(MyError.unknown(error))
    }
  }

  func loadDeparturesForStops(stops: [VGN.Stop]) async {
    var departuresByStopId = await VGN.loadDeparturesForStops(stops: stops)

    if case .loaded(let departures) = self.departures {
      departures.keys.forEach { stopId in
        let departures = departuresByStopId[stopId]
        departuresByStopId[stopId] = departures
      }
    }
    self.departures = .loaded(departuresByStopId)
  }
}
