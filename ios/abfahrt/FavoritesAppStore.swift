//
//  FavoritesAppStore.swift
//  abfahrt
//
//  Created by Colin Busch on 22.02.26.
//

import Foundation
import WidgetKit

@MainActor
final class FavoritesAppStore: ObservableObject {

  @Published private(set) var favorites: [FavoriteV2] = []

  private let storage = FavoritesBaseStore.shared

  init() {
    reload()
  }

  func reload() {
    favorites = (try? storage.load()) ?? []
  }

  func add(_ favorite: FavoriteV2) {
    var current = favorites.map { item in
      if item.stopId == favorite.stopId {
        return favorite
      } else {
        return item
      }
    }
    if current.contains(where: { item in item.stopId == favorite.stopId }) == false {
      current.append(favorite)
    }
    storage.save(current)
    reload()
    WidgetCenter.shared.reloadAllTimelines()
  }

  func remove(_ id: Int) {
    var current = favorites
    current.removeAll { favorite in favorite.stopId == id }
    storage.save(current)
  }

  func remove(at offsets: IndexSet) {
    var current = favorites
    current.remove(atOffsets: offsets)
    storage.save(current)
    reload()
    WidgetCenter.shared.reloadAllTimelines()
  }
}
