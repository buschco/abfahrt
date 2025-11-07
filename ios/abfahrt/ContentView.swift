//
//  ContentView.swift
//  abfahrt
//
//  Created by Colin Busch on 19.01.25.
//

import SwiftData
import SwiftUI

struct ContentView: View {
  @State private var visibleStationSelector = false
  @EnvironmentObject private var vgnStore: VGNStore

  var body: some View {
    HStack {
      switch vgnStore.vgn {
      case .loading:
        ProgressView("Loading vgn data…")
          .task {
            await vgnStore.load()
          }
      case .failed(let error):
        VStack {
          Text(error.localizedDescription)
            .font(.caption)
            .foregroundStyle(.secondary)
          Button("Retry") {
            vgnStore.vgn = .loading
          }
          .buttonStyle(.borderedProminent)
        }
      case .loaded(let vgn):
        Button(action: {
          visibleStationSelector.toggle()
        }) {
          Label("Add a Departure", systemImage: "plus")
        }.sheet(isPresented: $visibleStationSelector) {
          StationSelector()
        }
      }
    }
  }
}

struct ContentViewPreview: View {
  @StateObject private var vgnStore = VGNStore()

  var body: some View {
    ContentView()
      .environmentObject(vgnStore)
  }
}

#Preview {
  ContentViewPreview()
}
