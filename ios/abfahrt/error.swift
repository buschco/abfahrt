import Foundation
import SwiftUI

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

  static func clear(prefix: String) throws {
    let cacheDirectory = try FileManager.default.url(
      for: .cachesDirectory,
      in: .userDomainMask,
      appropriateFor: nil,
      create: false
    )

    let fileURLs = try FileManager.default.contentsOfDirectory(
      at: cacheDirectory,
      includingPropertiesForKeys: nil
    )

    for fileURL in fileURLs where fileURL.lastPathComponent.hasPrefix(prefix) {
      try FileManager.default.removeItem(at: fileURL)
    }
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

    let willStore = mode == nil || mode?.contains(where: { m in m == .noStore }) == false
    let willUseStored = mode == nil || mode?.contains(where: { m in m == .noCache }) == false

    print("[cache] \(key) (willStore \(willStore), willUseStored \(willUseStored))")
    let fileURL = try fileURLForCache(named: key)

    if willUseStored {
      if let data = try? Data(contentsOf: fileURL),
        let decoded = try? JSONDecoder().decode(T.self, from: data)
      {
        print("[cache] \(key) returning stored result")
        return decoded
      }
    }

    print("[cache] \(key) fetching")

    let value = try await loadRemote()

    let encoded = try JSONEncoder().encode(value)

    if willStore {
      print("[cache] \(key) storing")

      try encoded.write(to: fileURL, options: .atomic)
    }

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
