//
//  FavoritesBaseStore.swift
//  abfahrt
//
//  Created by Colin Busch on 22.02.26.
//

import Foundation

struct FavoriteV2: Codable & Hashable {
  var stopId: Int
  var departureIds: Set<String>
}

final class FavoritesBaseStore {
  static let shared = FavoritesBaseStore()
  private let suiteName = "group.F7A9P9B45M.buschco.abfahrt"
  private let key = "favorites-v2"

  private var defaults: UserDefaults {
    UserDefaults(suiteName: suiteName)!
  }

  func load() throws -> [FavoriteV2] {
    guard let data = defaults.data(forKey: key) else { return [] }
    return try JSONDecoder().decode([FavoriteV2].self, from: data)
  }

  func save(_ favorites: [FavoriteV2]) {
    do {
      let data = try JSONEncoder().encode(favorites)
      defaults.set(data, forKey: key)
    } catch {
      print("Encoding error:", error)
    }
  }
}
