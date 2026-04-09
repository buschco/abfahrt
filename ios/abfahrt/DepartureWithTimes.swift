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
    VStack(alignment: .leading, spacing: 2) {

      VStack(alignment: .leading) {
        HStack {
          Text(departure.name)
            .bold()
            .foregroundColor(.white)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(departure.color())
            .cornerRadius(5)
          Text("to \(departure.formatDirections())").font(.callout).foregroundStyle(.secondary)
        }

      }

      VStack(alignment: .leading, spacing: 2) {
        let showDirectionPostfix = departure.getShouldDisplayDirectionInTimes(count)

        ForEach(departure.times.prefix(count)) { time in

          let directionInfo =
            if showDirectionPostfix {
              " (\(time.direction))"
            } else { "" }
          HStack(spacing: 3) {
            Text("in \(time.time, style: .relative)\(directionInfo)")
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
