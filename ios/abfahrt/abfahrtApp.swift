//
//  abfahrtApp.swift
//  abfahrt
//
//  Created by Colin Busch on 19.01.25.
//

import CoreData
import SwiftData
import SwiftUI

@main
struct abfahrtApp: App {
  @StateObject private var vgnStore = VGNStore()
  var sharedModelContainer: ModelContainer = createSharedModelContainer()

  var body: some Scene {
    WindowGroup {
      ContentView()
        .task {
          await vgnStore.loadAllStops(noCache: false)
        }.environmentObject(vgnStore)
    }
    .modelContainer(sharedModelContainer)
  }
}
