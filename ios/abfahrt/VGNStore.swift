import SwiftUI

@MainActor
class VGNStore: ObservableObject {
  @Published var vgn: Loadable<VGN> = .loading
  @Published var departures: Loadable<[Int: Loadable<[VGN.Stop.Departure]>]> = .loading

  func loadUncached() async {
    do {
      self.vgn = .loading
      let nextVgn = try await VGN.loadStations()
      self.vgn = .loaded(nextVgn)
    } catch {
      self.vgn = .failed(MyError.unknown(error))
    }
  }

  private static func fileURL() throws -> URL {
    try FileManager.default.url(
      for: .documentDirectory,
      in: .userDomainMask,
      appropriateFor: nil,
      create: false
    )
    .appendingPathComponent("vgn-v1.data")
  }

  func loadAllStops() async {
    do {
      self.vgn = .loading

      let task = Task<VGN, Error> {
        let fileURL = try Self.fileURL()
        guard let data = try? Data(contentsOf: fileURL) else {
          let nextVgn = try await VGN.loadStations()
          let data = try JSONEncoder().encode(nextVgn)
          let outfile = try Self.fileURL()
          try data.write(to: outfile)
          return nextVgn
        }

        return try JSONDecoder().decode(VGN.self, from: data)
      }

      let nextVgn = try await task.value
      self.vgn = .loaded(nextVgn)
    } catch {
      self.vgn = .failed(MyError.unknown(error))
    }
  }

  func loadDeparturesForStops(stops: [VGN.Stop]) async {
    print(
      "load for \(stops.count): \(stops.map{stop in stop.id.formatted()}.joined(separator: ", "))"
    )
    await withTaskGroup(
      of: (
        stopId: Int,
        departures: Loadable<[VGN.Stop.Departure]>
      ).self
    ) {
      group in
      for stop in stops {
        group.addTask {
          do {
            let departures = try await stop.loadDepartures()
            return (stopId: stop.id, departures: Loadable.loaded(departures))
          } catch {
            return (stopId: stop.id, departures: Loadable.failed(.unknown(error)))
          }
        }
      }

      var departuresByStopId = [Int: Loadable<[VGN.Stop.Departure]>]()

      if case .loaded(let departures) = self.departures {
        departures.forEach { (stopId, departures) in
          departuresByStopId[stopId] = departures
        }
      }

      for await (stopId, departures) in group {
        departuresByStopId[stopId] = departures
      }

      self.departures = .loaded(departuresByStopId)
    }
  }
}
