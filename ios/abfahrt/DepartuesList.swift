import SwiftData
import SwiftUI

struct DeparturesList: View {
    let stop: VGN.Stop
    @State private var departures: [VGN.Stop.Departure] = []
    @EnvironmentObject private var vgnStore: VGNStore

    var body: some View {
        HStack {
            List(departures, id: \.id) { departure in
                VStack(alignment: .leading) {
                    HStack {
                        Text(departure.name)
                        Text("to \(departure.direction)")
                    }
                    .font(.headline)
                    ForEach(departure.times) { time in
                        VStack(alignment: .leading) {
                            Text(
                                time.time.formatted(
                                    date: .omitted, time: .complete
                                )
                            )
                        }
                    }
                }
            }
        }
        .navigationTitle(stop.name)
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

#Preview {
}
