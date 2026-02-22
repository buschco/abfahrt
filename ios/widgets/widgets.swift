//
//  widgets.swift
//  widgets
//
//  Created by Colin Busch on 16.11.25.
//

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
      return Timeline(entries: [], policy: .atEnd)
    }

    let departures = departuresByStopId[firstFavorite.stopId]

    guard let departures = departures else {
      return Timeline(entries: [], policy: .atEnd)
    }

    let data = [
      DeparturesEntry.DeparturesEntryData(
        favorite: firstFavorite,
        stop: stop,
        departures: departures
      )
    ]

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
    let favorite: FavoriteV2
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
          DepartureWithTimes(count: 2, departure: departureWithTimes)
        }

      } else {
        Text("empty")
      }
    }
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
