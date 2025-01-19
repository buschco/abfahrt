import SwiftUI

@MainActor
class VGNStore: ObservableObject {
    @Published var vgn: VGN = VGN(stops: [])

    private static func fileURL() throws -> URL {
        try FileManager.default.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: false
        )
        .appendingPathComponent("vgn.data")
    }

    func load() async throws {
        let task = Task<VGN, Error> {
            let fileURL = try Self.fileURL()
            guard let data = try? Data(contentsOf: fileURL) else {
                let nextVgn = try await VGN.load()
                let data = try JSONEncoder().encode(nextVgn)
                let outfile = try Self.fileURL()
                try data.write(to: outfile)
                return nextVgn
            }

            return try JSONDecoder().decode(VGN.self, from: data)
        }

        self.vgn = try await task.value
    }
}
