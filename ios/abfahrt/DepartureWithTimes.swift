//
//  DepartureWithTimes.swift
//  abfahrt
//
//  Created by Colin Busch on 17.02.26.
//

import SwiftUI

struct DepartureWithTimes: View {
  let count: Int
  let departure: VGN.Stop.Departure
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {

      VStack(alignment: .leading) {
        HStack {
          Image(systemName: departure.product.toSFSymbol())
          Text(departure.name)
        }
        Text("to \(departure.formatDirections())").font(.callout).foregroundStyle(.secondary)
      }

      VStack(alignment: .leading, spacing: 2) {
        let showDirectionPostfix = departure.getShouldDisplayDirectionInTimes(count)

        ForEach(departure.times.prefix(count)) { time in
          let timeStr = formatter.localizedString(for: time.time, relativeTo: Date())
          VStack(alignment: .leading, spacing: 2) {
            if showDirectionPostfix {
              Text(
                "\(timeStr) (\(time.direction))"
              )
            } else {
              Text(timeStr)
            }
          }
        }
      }
    }
  }
}

#Preview {
  HStack {
    DepartureWithTimes(
      count: 3,
      departure: .sampleDeparture()
    )
  }.padding(103)
}
