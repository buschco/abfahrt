import SwiftData
import SwiftUI

struct DepartureSelectorList: View {
  let stop: VGN.Stop
  @State private var departures: [VGN.Stop.Departure] = []
  @State private var selectedDepartues = Set<String>()

  var body: some View {
    VStack(alignment: .center, spacing: 6) {
      List(
        departures,
        id: \.id,
        selection: $selectedDepartues
      ) { departure in
        VStack(alignment: .leading) {
          HStack {
            Image(systemName: departure.product.toSFSymbol())
            Text(departure.name)
            Text("to \(departure.direction)")
          }
          .font(.headline)
          ForEach(departure.times) { time in
            VStack(alignment: .leading) {
              Text(
                formatter.localizedString(
                  for: time.time, relativeTo: Date()
                )
              )
            }
          }
        }
      }
    }
    .safeAreaInset(edge: .bottom, spacing: 0) {
      Button("Add to your Favorites") {

      }
      .controlSize(.large)
      .buttonStyle(.borderedProminent)
    }
    .navigationTitle("Select Trips")
    .environment(\.editMode, .constant(.active))
    .onAppear {
      Task {
        do {
          departures = try await stop.loadDepartures()
        } catch {
          fatalError(error.localizedDescription)
        }
      }
    }
  }
}

struct DepartureSelectorPreview: View {
  @StateObject private var vgnStore = VGNStore()

  var body: some View {
    WithDataPreview(state: $vgnStore.vgn) { vgn in
      DepartureSelectorList(stop: vgn.stops.first!)

    }
    .task {
      await vgnStore.load()
    }
  }
}

#Preview {
  NavigationStack {
    DepartureSelectorPreview()
  }
}
