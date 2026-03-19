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
  let relative: Bool?

  init(
    count: Int,
    departure: VGN.Stop.Departure,
    relative: Bool? = true
  ) {
    self.count = count
    self.departure = departure
    self.relative = relative
  }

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
          let timeStr =
            if relative == true {
              formatter.localizedString(
                for: time.time, relativeTo: Date()
              )
            } else {
              time.time.formatted(
                date: .omitted, time: .shortened
              )
            }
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

#Preview {
  HStack {
    DepartureWithTimes(
      count: 3,
      departure: .sampleDeparture(),
      relative: false
    )
  }.padding(103)
}
