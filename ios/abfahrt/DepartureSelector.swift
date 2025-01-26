import SwiftData
import SwiftUI

struct DepartureSelector: View {
    @State private var searchText = ""
    @EnvironmentObject private var vgnStore: VGNStore

    var body: some View {
        NavigationStack {
            List(searchResults, id: \.id) { stop in
                NavigationLink(stop.name, value: stop)
            }
            .navigationDestination(for: VGN.Stop.self) { stop in
                HStack {
                    DeparturesList(stop: stop)

                }
                .navigationTitle(stop.name)
            }
            .navigationTitle("Select a Station")
            .searchable(text: $searchText)
            .refreshable {
                do {
                    try await vgnStore.load()
                } catch {
                    fatalError(error.localizedDescription)
                }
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

#Preview {
    DepartureSelector()
}
