//
//  widgets.swift
//  widgets
//
//  Created by Colin Busch on 16.11.25.
//

import SwiftUI
import WidgetKit

enum WidgetError: Error {
  case stopNotFound(String)
  case unknown(Error)
}

struct Provider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> DeparturesEntry {
    DeparturesEntry(
      error: nil,
      date: Date(),
      configuration: ConfigurationAppIntent(),
      data: nil
    )
  }

  func snapshot(
    for configuration: ConfigurationAppIntent, in context: Context
  ) async -> DeparturesEntry {
    DeparturesEntry(
      error: nil,
      date: Date(),
      configuration: configuration,
      data: nil
    )
  }

  func timeline(
    for configuration: ConfigurationAppIntent,
    in context: Context
  ) async -> Timeline<DeparturesEntry> {
    let vgn = try! await VGN.loadStations()
    let favorites = (try? FavoritesBaseStore.shared.load()) ?? []

    let firstFavorite = favorites.first

    guard let firstFavorite = firstFavorite else {
      return Timeline(entries: [], policy: .atEnd)
    }

    let departuresByStopId = await VGN.loadDeparturesForStops(
      stopIds: [firstFavorite.stopId]
    )

    let stop = vgn.getStop(id: firstFavorite.stopId)

    guard let stop = stop else {
      return Timeline(
        entries: [
          DeparturesEntry(
            error: .stopNotFound(
              "stop with id \(firstFavorite.stopId) was not found"
            ),
            date: Date(),
            configuration: configuration,
            data: []
          )
        ], policy: .never)
    }

    let departures = departuresByStopId[firstFavorite.stopId]

    guard let departures = departures else {
      return Timeline(entries: [], policy: .atEnd)
    }

    let data = [
      DeparturesEntryData(
        favorite: firstFavorite,
        stop: stop,
        departures: departures.filter({ departure in
          firstFavorite.departureIds.contains(departure.id)
        })
      )
    ]

    return Timeline(
      entries: [
        DeparturesEntry(
          error: nil,
          date: Date(),
          configuration: configuration,
          data: data
        )
      ], policy: .atEnd)
  }
}

struct DeparturesEntry: TimelineEntry {
  let error: WidgetError?
  let date: Date
  let configuration: ConfigurationAppIntent
  let data: [DeparturesEntryData]?
}

struct widgetsEntryView: View {
  var entry: Provider.Entry

  var body: some View {
    VStack(alignment: .leading) {

      if let data = entry.data?.first {
        Text(data.stop.name).textCase(.uppercase).font(.caption)
        ForEach(data.departures) { departureWithTimes in
          DepartureWithTimes(
            count: 2,
            departure: departureWithTimes,
            relative: false
          )
        }
        Spacer()
        Text("last refresh: \(entry.date.formatted(date: .omitted, time: .shortened))").font(
          .caption
        ).foregroundStyle(.secondary)
      } else {
        Text("empty")
      }
    }.stretch()
  }
}

struct widgets: Widget {
  let kind: String = "widgets"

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
    error: nil,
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
