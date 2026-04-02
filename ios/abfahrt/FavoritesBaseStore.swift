//
//  FavoritesBaseStore.swift
//  abfahrt
//
//  Created by Colin Busch on 22.02.26.
//

import Foundation

struct StoredFavoriteV2: Codable & Hashable {
  var stopId: Int
  var departureIds: Set<String>
}

struct StoredFavoriteV3: Codable & Hashable {
  var version: String
  var stopId: Int
  var departureId: String
}

struct Favorite: Codable & Hashable & Identifiable {
  var stopId: Int
  var departureId: String
  var id: String {
    "\(stopId)-\(departureId)"
  }
}

final class FavoritesBaseStore {
  static let shared = FavoritesBaseStore()
  private let suiteName = "group.F7A9P9B45M.buschco.abfahrt"
  private let key = "favorites-v2"

  private var defaults: UserDefaults {
    UserDefaults(suiteName: suiteName)!
  }

  func load() throws -> [Favorite] {
    guard let data = defaults.data(forKey: key) else { return [] }

    if let storedFavoritesV3 = try? JSONDecoder().decode([StoredFavoriteV3].self, from: data) {
      return storedFavoritesV3.map { storedFavorite in
        .init(
          stopId: storedFavorite.stopId,
          departureId: storedFavorite.departureId
        )
      }
    }

    if let favoritesV2 = try? JSONDecoder().decode([StoredFavoriteV2].self, from: data) {
      let migrated: [Favorite] = favoritesV2.flatMap { favorite in
        favorite.departureIds.map { departureId in
          .init(
            stopId: favorite.stopId,
            departureId: departureId
          )
        }
      }

      save(migrated)
      print("Migrated FavoriteV2 → FavoriteV3")
      return migrated
    }

    return []
  }

  func save(_ favorites: [Favorite]) {
    do {
      let data = try JSONEncoder().encode(
        favorites.map { favorite in
          StoredFavoriteV3(
            version: "3",
            stopId: favorite.stopId,
            departureId: favorite.departureId,
          )
        })
      defaults.set(data, forKey: key)
    } catch {
      print("Encoding error:", error)
    }
  }

  private func migrateV2ToV3() throws {

    print("Unknown favorites format, skipping migration")
  }
}
