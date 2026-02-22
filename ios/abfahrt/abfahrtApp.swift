//
//  abfahrtApp.swift
//  abfahrt
//
//  Created by Colin Busch on 19.01.25.
//

import CoreData
import SwiftUI

@main
struct abfahrtApp: App {
  @StateObject private var vgnStore = VGNStore()
  @State private var favorites = FavoritesAppStore()

  var body: some Scene {
    WindowGroup {
      ContentView()
        .task {
          await vgnStore.loadAllStops(noCache: false)
        }
        .environmentObject(vgnStore)
        .environmentObject(favorites)
    }
    .backgroundTask(
      .appRefresh("dev.busch.abfahrt.refresh"),
    ) {
      do {
        let favorites = (try? FavoritesBaseStore.shared.load()) ?? []

        try? await VGNStore.loadFavorites(favorites: favorites)

      } catch {}

    }
  }
}
