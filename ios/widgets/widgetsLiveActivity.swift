//
//  widgetsLiveActivity.swift
//  widgets
//
//  Created by Colin Busch on 16.11.25.
//

import ActivityKit
import SwiftUI
import WidgetKit

func formatTimeShort(_ time: Date) -> String {
  let shortFormatter = RelativeDateTimeFormatter()
  shortFormatter.unitsStyle = .abbreviated
  return shortFormatter.localizedString(
    for: time,
    relativeTo: Date()
  )
}

func formatTimeLong(_ time: Date) -> String {
  let shortFormatter = RelativeDateTimeFormatter()
  return shortFormatter.localizedString(
    for: time,
    relativeTo: Date()
  )
}

struct DeparturesEntryData: Codable & Hashable {
  let favorite: FavoriteV2
  let stop: VGN.Stop
  let departures: [VGN.Stop.Departure]

  static func sample() -> Self {
    let stop = VGN.Stop.sampleStop()
    let deprature = VGN.Stop.Departure.sampleDeparture()
    return .init(
      favorite: .init(
        stopId: stop.id,
        departureIds: [deprature.id]
      ),
      stop: stop,
      departures: [deprature]
    )
  }

  static func none() -> Self {
    let stop = VGN.Stop.sampleStop()

    return .init(
      favorite: .init(
        stopId: stop.id,
        departureIds: ["none"]
      ),
      stop: stop,
      departures: []
    )
  }
}

struct widgetsAttributes: ActivityAttributes {
  public struct ContentState: Codable & Hashable {
    let data: DeparturesEntryData
  }
  var name: String
}

struct widgetsLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: widgetsAttributes.self) { context in
      VStack {
        if let departure = context.state.data.departures.first {
          VStack(alignment: .leading) {
            VStack(alignment: .center) {
              Text(context.state.data.stop.name)
            }.stretch()
            HStack {
              Image(
                systemName:
                  departure.product.toSFSymbol()
              )
              Text(departure.name)
            }

            if let departureTimes = context.state.data.departures.first?.times,
              !departureTimes.isEmpty
            {
              VStack(alignment: .leading) {
                ForEach(departureTimes) { time in
                  let timeStr = formatter.localizedString(
                    for: time.time, relativeTo: Date()
                  )

                  Text("to \(time.direction) \(timeStr)")
                }
              }.stretch()

            } else {
              Text("no more departures in next hour")
            }
          }.stretch()
        } else {
          Text("no more departures in next hour")
        }
      }
      .padding()
      .activityBackgroundTint(Color.white)
      .activitySystemActionForegroundColor(Color.red)

    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          VStack(alignment: .leading) {
            Text(context.state.data.stop.name)
            if let departure = context.state.data.departures.first {
              HStack {
                Image(
                  systemName:
                    departure.product.toSFSymbol()
                )
                Text(departure.name)
              }
            }
          }
        }
        DynamicIslandExpandedRegion(.trailing) {
          if let departure = context.state.data.departures.first?.times.first {
            VStack(alignment: .trailing) {
              Text("to \(departure.direction)")
              Text(
                formatTimeLong(departure.time)
              )
            }
          } else {
            Text("no departures in next hour")
              .multilineTextAlignment(.trailing)
          }
        }
        DynamicIslandExpandedRegion(.bottom) {
          if let departureTimes = context.state.data.departures.first?.times,
            !departureTimes.isEmpty
          {

            VStack(alignment: .leading) {
              ForEach(departureTimes.dropFirst().prefix(3)) { time in
                let timeStr = formatter.localizedString(
                  for: time.time, relativeTo: Date()
                )

                Text("to \(time.direction) \(timeStr)")
              }
            }.stretch()
          } else {
            Text("no more departures in next hour")
          }
        }
      } compactLeading: {
        Text(context.state.data.stop.name)
      } compactTrailing: {
        if let departureTime = context.state.data.departures.first?.times.first?.time {
          Text(
            formatTimeShort(departureTime)
          )
        } else {
          Text("-")
        }
      } minimal: {
        if let departure = context.state.data.departures.first {
          Image(systemName: departure.product.toSFSymbol())
        }
      }
      // .widgetURL(URL(string: "http://www.apple.com"))
      .keylineTint(Color.red)
    }
  }
}

extension widgetsAttributes {
  fileprivate static var preview: widgetsAttributes {
    widgetsAttributes(name: "World")
  }
}

extension widgetsAttributes.ContentState {
  fileprivate static var sample: widgetsAttributes.ContentState {
    widgetsAttributes.ContentState(data: .sample())
  }

  fileprivate static var none: widgetsAttributes.ContentState {
    widgetsAttributes.ContentState(data: .none())
  }
}

#Preview("Notification", as: .content, using: widgetsAttributes.preview) {
  widgetsLiveActivity()
} contentStates: {
  widgetsAttributes.ContentState.sample
  widgetsAttributes.ContentState.none
}
