import CoreData
import Foundation
import SwiftData

@Model
final class FavoriteV1 {
  var stopId: Int = 510
  var departureIds: Set<String> = ["U2-Flughafen"]

  init(stopId: Int, departureIds: Set<String>) {
    self.stopId = stopId
    self.departureIds = departureIds
  }
}

var createSharedModelContainer = {
  let schemaArray = [FavoriteV1.self]
  let schema = Schema(schemaArray)

  #if DEBUG && !targetEnvironment(simulator)
    let modelConfiguration = ModelConfiguration(
      schema: schema,
      isStoredInMemoryOnly: false,
      cloudKitDatabase: .automatic
    )
  #elseif DEBUG
    let modelConfiguration = ModelConfiguration(
      schema: schema,
      isStoredInMemoryOnly: true,
      cloudKitDatabase: .none
    )
  #else
    let modelConfiguration = ModelConfiguration(
      schema: schema,
      isStoredInMemoryOnly: false,
      cloudKitDatabase: .automatic
    )
  #endif

  do {
    #if false && DEBUG && !targetEnvironment(simulator)
      // Use an autorelease pool to make sure Swift deallocates the persistent
      // container before setting up the SwiftData stack.
      try autoreleasepool {
        let desc = NSPersistentStoreDescription(url: modelConfiguration.url)
        let opts = NSPersistentCloudKitContainerOptions(
          containerIdentifier: "iCloud.dev.busch.abfahrt")
        desc.cloudKitContainerOptions = opts
        // Load the store synchronously so it completes before initializing the
        // CloudKit schema.
        desc.shouldAddStoreAsynchronously = false
        if let mom = NSManagedObjectModel.makeManagedObjectModel(for: schemaArray) {
          let container = NSPersistentCloudKitContainer(name: "Favorites", managedObjectModel: mom)
          container.persistentStoreDescriptions = [desc]
          container.loadPersistentStores { _, err in
            if let err {
              fatalError(err.localizedDescription)
            }
          }
          // Initialize the CloudKit schema after the store finishes loading.
          try container.initializeCloudKitSchema()
          // Remove and unload the store from the persistent container.
          if let store = container.persistentStoreCoordinator.persistentStores.first {
            try container.persistentStoreCoordinator.remove(store)
          }
        }
      }
    #endif
    let modelContext = try ModelContainer(
      for: schema,
      configurations: [modelConfiguration]
    )
    return modelContext
  } catch {
    fatalError(
      "Could not create ModelContainer: \(error)"
    )
  }
}
