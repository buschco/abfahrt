//
//  ViewHelpers.swift
//  abfahrt
//
//  Created by Colin Busch on 09.11.25.
//

import SwiftUI

extension View {
  func stretch(_ alignment: Alignment = Alignment.topLeading) -> some View {
    return self.frame(
      maxWidth: .infinity,
      alignment: alignment
    )
  }
  func paddingOrDefault(
    _ padding: CGFloat
  ) -> some View {
    #if compiler(>=5.9)
      if #available(iOSApplicationExtension 17.0, *) {
        return self
      } else {
        return self.padding(padding)
      }
    #else
      return self.padding(padding)
    #endif
  }
}

struct ShowingSheetKey: EnvironmentKey {
  static let defaultValue: Binding<Bool>? = nil
}

extension EnvironmentValues {
  var showingSheet: Binding<Bool>? {
    get { self[ShowingSheetKey.self] }
    set { self[ShowingSheetKey.self] = newValue }
  }
}

#Preview {
  VStack {
    HStack {
      Text("no stretch")
    }.background(Color.red)
    HStack {
      Text("stretch")
    }.stretch().background(Color.red)
  }
}
