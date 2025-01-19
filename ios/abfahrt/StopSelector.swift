import SwiftUI

struct StopSelector: View {
    @State private var searchText = ""
    @EnvironmentObject private var vgnStore: VGNStore

    var body: some View {
        NavigationStack {
            List {
                ForEach(searchResults, id: \.id) { stop in
                    Text(stop.name)
                }
            }
            .navigationTitle("Stops")
        }
        .searchable(text: $searchText)
        .refreshable {
            do {
                try await vgnStore.load()
            } catch {
                fatalError(error.localizedDescription)
            }
        }
    }

    var searchResults: [VGN.Stop] {
        if searchText.isEmpty {
            return vgnStore.vgn.stops
        } else {
            return vgnStore.vgn.stops.filter { stop in stop.name.contains(searchText) }
        }
    }
}
