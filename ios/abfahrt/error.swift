import Foundation

enum MyError: Error {
  case notFound(String)
  case runtimeError(String)
  case unknown(Error)
}

enum Loadable<Data> {
  case loading
  case loaded(Data)
  case failed(MyError)
}

let formatter = RelativeDateTimeFormatter()

struct DiskCache {

  enum CacheMode {
    case noCache, noStore
  }

  static func load<T: Codable & Hashable>(
    key: String,
    _ loadRemote: @escaping () async throws -> T
  ) async throws -> T {
    return try await load(key: key, mode: nil, loadRemote)
  }

  static func load<T: Codable & Hashable>(
    key: String,
    mode: [CacheMode]?,
    _ loadRemote: @escaping () async throws -> T
  ) async throws -> T {

    let fileURL = try fileURLForCache(named: key)

    if mode?.contains(where: { m in m == .noCache }) == false {
      if let data = try? Data(contentsOf: fileURL),
        let decoded = try? JSONDecoder().decode(T.self, from: data)
      {
        return decoded
      }
    }

    let value = try await loadRemote()

    let encoded = try JSONEncoder().encode(value)
    try encoded.write(to: fileURL, options: .atomic)

    return value
  }

  private static func fileURLForCache(named name: String) throws -> URL {
    try FileManager.default.url(
      for: .cachesDirectory,
      in: .userDomainMask,
      appropriateFor: nil,
      create: false
    )
    .appendingPathComponent(name)
  }
}
