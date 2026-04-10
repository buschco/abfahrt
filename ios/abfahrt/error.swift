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
    mode: [CacheMode]?,
    _ loadRemote: @escaping () async throws -> T
  ) async throws -> T {

    let willStore = mode == nil || mode?.contains(where: { m in m == .noStore }) == false
    let willUseStored = mode == nil || mode?.contains(where: { m in m == .noCache }) == false

    print("[cache] \(key) (willStore \(willStore), willUseStored \(willUseStored))")
    let tempUrl = try? FileManager.default.url(
      for: .cachesDirectory,
      in: .userDomainMask,
      appropriateFor: nil,
      create: false
    )
    .appendingPathComponent(key)
    let localUrl = Bundle.main.url(forResource: key, withExtension: nil)

    if willUseStored {
      let tempData: T? =
        if let tempUrl = tempUrl {
          loadFromDisk(tempUrl, as: T.self)
        } else { nil }
      if let data = tempData {
        print("[cache] \(key) returning stored cached result")
        Task {
          print("[cache] \(key) fetching fresh async")
          try? await loadFromRemote(
            key: key,
            as: T.self,
            to: tempUrl,
            willStore: willStore,
            loadRemote: loadRemote
          )
        }
        return data
      }
      let localData: T? =
        if let localUrl = localUrl {
          loadFromDisk(localUrl, as: T.self)
        } else { nil }
      if let data = localData {
        print("[cache] \(key) returning stored local result")
        Task {
          print("[cache] \(key) fetching fresh async")
          try? await loadFromRemote(
            key: key,
            as: T.self,
            to: tempUrl,
            willStore: willStore,
            loadRemote: loadRemote
          )
        }
        return data
      }
    }

    print("[cache] \(key) fetching")

    return try await loadFromRemote(
      key: key,
      as: T.self,
      to: tempUrl,
      willStore: willStore,
      loadRemote: loadRemote
    )
  }

  static func loadFast<T: Codable & Hashable>(
    key: String,
    _ loadRemote: @escaping () async throws -> T
  ) -> T? {

    let willStore = true

    print("[cache] load fast \(key)")
    let tempUrl = try? FileManager.default.url(
      for: .cachesDirectory,
      in: .userDomainMask,
      appropriateFor: nil,
      create: false
    )
    .appendingPathComponent(key)
    let localUrl = Bundle.main.url(forResource: key, withExtension: nil)

    let tempData: T? =
      if let tempUrl = tempUrl {
        loadFromDisk(tempUrl, as: T.self)
      } else { nil }

    if let data = tempData {
      print("[cache] \(key) returning stored cached result")
      Task {
        print("[cache] \(key) fetching fresh async")
        try? await loadFromRemote(
          key: key,
          as: T.self,
          to: tempUrl,
          willStore: willStore,
          loadRemote: loadRemote
        )
      }
      return data
    }

    let localData: T? =
      if let localUrl = localUrl {
        loadFromDisk(localUrl, as: T.self)
      } else { nil }

    if let data = localData {
      print("[cache] \(key) returning stored local result")
      Task {
        print("[cache] \(key) fetching fresh async")
        try? await loadFromRemote(
          key: key,
          as: T.self,
          to: tempUrl,
          willStore: willStore,
          loadRemote: loadRemote
        )
      }
      return data
    }
    return nil

  }

  private static func loadFromRemote<T: Codable & Hashable>(
    key: String,
    as type: T.Type,
    to: URL?,
    willStore: Bool,
    loadRemote: @escaping () async throws -> T
  ) async throws -> T {
    let value = try await loadRemote()

    let encoded = try JSONEncoder().encode(value)

    if let to = to, willStore {
      print("[cache] \(key) storing")

      try encoded.write(to: to, options: .atomic)
    }

    return value
  }

  private static func loadFromDisk<T: Codable & Hashable>(
    _ url: URL,
    as type: T.Type
  ) -> T? {
    guard
      let data = try? Data(contentsOf: url),
      let decoded = try? JSONDecoder().decode(T.self, from: data)
    else {
      return nil
    }

    return decoded
  }
}
