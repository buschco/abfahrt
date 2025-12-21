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
          let favoriteDeparturesSameDirectionDuplicated = departures.filter { departure in
            return favorite.departureIds.contains(departure.id)
          }

          let favoriteLines = Dictionary(
            grouping: favoriteDeparturesSameDirectionDuplicated,
            by: {
              departure in
              return "\(departure.name)-\(departure.directionType)"
            }
          )

          return DeparturesEntry.DeparturesEntryData(
            favorite: favorite,
            stop: stop,
            departures: favoriteLines.map { (lineId, departures) in
              return .init(
                product: departures[0].product,
                name: departures[0].name,
                lineId: lineId,
                departures: departures)
            }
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
    let departures: [DepartureGroup]
  }

  struct DepartureGroup: Identifiable {
    let product: VGN.Product
    let name: String
    let lineId: String
    var id: String { lineId }
    let departures: [VGN.Stop.Departure]
  }
}

struct widgetsEntryView: View {
  var entry: Provider.Entry

  var body: some View {
    VStack(alignment: .leading) {
      if let data = entry.data?[0] {
        ForEach(data.departures) { departureGroup in
          VStack(alignment: .leading) {
            HStack {
              Image(
                systemName: departureGroup.product.toSFSymbol()
              )
              Text(departureGroup.name)
            }
            Text(
              "to \(departureGroup.departures.map { departure in departure.direction }.joined(separator: "/"))"
            )
          }

          Spacer()

          VStack(alignment: .leading, spacing: 2) {
            let joinedTimes = departureGroup.departures.flatMap { departure in
              return departure.times.map { time in
                return (
                  "\(departure.direction)-\(time.time)",
                  departure.direction,
                  time
                )
              }
            }.sorted { a, b in return b.2.time > a.2.time }.prefix(3)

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
          }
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
          .init(
            product: .Subway,
            name: "U2",
            lineId: "U2",
            departures: [
              .sampleDeparture()
            ])
        ]
      )
    ]
  )
}
