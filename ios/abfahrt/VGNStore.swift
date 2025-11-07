import SwiftUI

@MainActor
class VGNStore: ObservableObject {
  @Published var vgn: Loadable<VGN> = .loading
  @Published var departures: [VGN.Stop.Departure] = []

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

  func load() async {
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
}
