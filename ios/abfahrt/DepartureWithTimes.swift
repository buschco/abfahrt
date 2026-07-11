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
    TimelineView(
      .explicit(
        [Date()]
          + departure.times.compactMap {
            time in
            if time.time > Date() {
              return time.time
            }
            return nil
          })
    ) { context in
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
          let timesFiltered =
            departure.getTimes(count: count, now: context.date)

          ForEach(timesFiltered.times) { time in

            let directionInfo =
              if timesFiltered.multipleEndStations {
                " (\(time.direction))"
              } else { "" }
            HStack(spacing: 3) {
              Text("in \(time.time, style: .relative)\(directionInfo)")
              if time.airConditioned == true {
                Image(systemName: "snowflake")
                  .foregroundStyle(.blue)
              }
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
      departure: .sampleDepartureCableCar()
    )
  }.padding(103)
}
