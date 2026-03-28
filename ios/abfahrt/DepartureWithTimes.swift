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

          let directionInfo =
            if showDirectionPostfix {
              " (\(time.direction))"
            } else { "" }
          HStack(spacing: 3) {
            if relative == true {
              Text("in ")
                + Text(
                  time.time, style: .relative
                ) + Text(directionInfo)
            } else {
              Text(
                time.time.formatted(
                  date: .omitted, time: .shortened
                )) + Text(directionInfo)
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
