//
//  ContentView.swift
//  abfahrt
//
//  Created by Colin Busch on 19.01.25.
//

import SwiftData
import SwiftUI

struct ContentView: View {
    @State private var visibleStopsSelector = false
    @EnvironmentObject private var vgnStore: VGNStore

    var body: some View {
        HStack {
            Text("\(vgnStore.vgn.stops.count) Stations available")
            Button(action: {
                visibleStopsSelector.toggle()
            }) {
                Label("Add a Departure", systemImage: "plus")
            }.sheet(isPresented: $visibleStopsSelector) {
                DepartureSelector()
            }
        }
    }

}

#Preview {
    ContentView()
}
