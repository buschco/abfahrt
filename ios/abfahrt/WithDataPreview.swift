//
//  WithDataPreview.swift
//  abfahrt
//
//  Created by Colin Busch on 26.10.25.
//
import SwiftData
import SwiftUI

struct WithDataPreview<Value, Content: View>: View {
  @Binding var state: Loadable<Value>
  let content: (Value) -> Content

  var body: some View {
    switch state {
    case .loading:
      ProgressView("Loading…")
    case .loaded(let value):
      content(value)
    case .failed(let error):
      VStack {
        Text("Failed to load data")
        Text(error.localizedDescription)
          .font(.caption)
          .foregroundStyle(.secondary)
        Button("Retry") {
          state = .loading
        }
        .buttonStyle(.borderedProminent)
      }
    }
  }
}
