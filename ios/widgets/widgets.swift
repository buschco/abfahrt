//
//  widgets.swift
//  widgets
//
//  Created by Colin Busch on 16.11.25.
//

import SwiftData
import SwiftUI
import WidgetKit

struct Provider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> DeparturesEntry {
    DeparturesEntry(
      date: Date(),
      configuration: ConfigurationAppIntent(),
      data: nil
    )
  }

  func snapshot(
    for configuration: ConfigurationAppIntent, in context: Context
  ) async -> DeparturesEntry {
    DeparturesEntry(
      date: Date(),
      configuration: configuration,
      data: nil
    )
  }

  func timeline(
    for configuration: ConfigurationAppIntent,
    in context: Context
  ) async -> Timeline<DeparturesEntry> {
    var entries: [DeparturesEntry] = []

    let vgn = try! await VGN.loadStations()
    var sharedModelContainer: ModelContainer = createSharedModelContainer()

    let fetchDescriptor = FetchDescriptor<FavoriteV1>()

    let favorites =
      try! await sharedModelContainer
      .mainContext.fetch(fetchDescriptor)

    let favoriteStops = favorites.compactMap { favorite in
      let stop = vgn.getStop(id: favorite.stopId)
      if let stop = stop {
        return (favorite, stop)
      } else {
        return nil
      }
    }

    let departuresByStopId = await VGN.loadDeparturesForStops(
      stops: favoriteStops.map {
        (favorite, stop) in stop
      })

    let data = favoriteStops.compactMap { (favorite, stop) in
      let departures = departuresByStopId[stop.id]
      if let departures = departures {
        if case .loaded(let departures) = departures {
          let favoriteDepartures = departures.filter { departure in
            return favorite.departureIds.contains(departure.id)
          }

          return DeparturesEntry.DeparturesEntryData(
            favorite: favorite,
            stop: stop,
            departures: departures
          )

        }
      }
      return nil
    }

    let currentDate = Date()
    for hourOffset in 0..<5 {
      let entryDate = Calendar.current.date(
        byAdding: .hour, value: hourOffset, to: currentDate
      )!

      let entry = DeparturesEntry(
        date: entryDate,
        configuration: configuration,
        data: data
      )
      entries.append(entry)
    }

    return Timeline(entries: entries, policy: .atEnd)
  }
}

struct DeparturesEntry: TimelineEntry {
  let date: Date
  let configuration: ConfigurationAppIntent
  let data: [DeparturesEntryData]?

  struct DeparturesEntryData {
    let favorite: FavoriteV1
    let stop: VGN.Stop
    let departures: [VGN.Stop.Departure]
  }
}

struct widgetsEntryView: View {
  var entry: Provider.Entry

  var body: some View {
    VStack(alignment: .leading) {
      if let data = entry.data?.first {
        ForEach(data.departures) { departureWithTimes in
          /*  VStack(alignment: .leading) {
              HStack {
                Image(
                  systemName: departureWithTimes.product.toSFSymbol()
                )
                Text(departureWithTimes.name)
              }
              Text(
                  "to \(departureWithTimes.directionType.toString())"
              )
            }
          
            Spacer()
          
            VStack(alignment: .leading, spacing: 2) {
              let joinedTimes = departureWithTimes.times
          
              let showDirectionPostfix =
                Set(
                  joinedTimes.map {
                    tripple in tripple.1
                  }
                ).count > 1
          
              ForEach(joinedTimes, id: \.0) { (id, direction, time) in
                let timeStr = formatter.localizedString(for: time.time, relativeTo: Date())
                VStack(alignment: .leading, spacing: 2) {
                  if showDirectionPostfix {
                    Text(
                      "\(timeStr) (\(direction))"
                    )
                  } else {
                    Text(timeStr)
                  }
          
                }
              }
            }*/
        }

      } else {
        Text("empty")
      }
    }
  }
}

struct widgets: Widget {
  let kind: String = "widgets"
  var sharedModelContainer: ModelContainer = createSharedModelContainer()

  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: kind, intent: ConfigurationAppIntent.self, provider: Provider()) {
      entry in
      widgetsEntryView(entry: entry)
        .containerBackground(.fill.tertiary, for: .widget)
    }

  }
}

extension ConfigurationAppIntent {
  fileprivate static var smiley: ConfigurationAppIntent {
    let intent = ConfigurationAppIntent()
    intent.favoriteEmoji = "😀"
    return intent
  }

  fileprivate static var starEyes: ConfigurationAppIntent {
    let intent = ConfigurationAppIntent()
    intent.favoriteEmoji = "🤩"
    return intent
  }
}

#Preview(as: .systemSmall) {
  widgets()
} timeline: {
  DeparturesEntry(
    date: .now,
    configuration: .starEyes,
    data: [
      .init(
        favorite: .init(
          stopId: 510, departureIds: ["U2 - Flughafen"]
        ),
        stop: .sampleStop(),
        departures: [
          .sampleDeparture()
        ]
      )
    ]
  )
}
