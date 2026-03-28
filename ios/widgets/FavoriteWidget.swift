//
//  widgets.swift
//  widgets
//
//  Created by Colin Busch on 16.11.25.
//

import AppIntents
import SwiftUI
import WidgetKit

enum WidgetError: Error {
  case stopNotFound(String)
  case unknown(Error)
}

struct FavoriteWidgetConfigurationIntent:
  WidgetConfigurationIntent
{
  static var title: LocalizedStringResource {
    "Configuration"
  }
  static var description: IntentDescription {
    "This is an example widget."
  }

  @Parameter(
    title: "Station",
    optionsProvider:
      FavoriteWidgetDynamicOptionsProviders.Station()
  )
  var stopId: Int?

  // @Parameter(title: "Departure", default: nil)
  // var departureId: String?
}

struct FavoriteStopQuery: EntityQuery {

  func entities(
    for identifiers: [Int]
  ) async throws -> [FavoriteStopEntity] {
    let vgn = try! await VGN.loadStations(noCache: false)

    return identifiers.compactMap { stopId in
      let stop = vgn.getStop(id: stopId)

      guard let stop = stop else {
        return nil
      }

      return .init(
        id: stopId,
        name: stop.name
      )
    }
  }

  func suggestedEntities() async throws -> [FavoriteStopEntity] {
    let favorites = try? FavoritesBaseStore.shared.load()
    let vgn = try! await VGN.loadStations(noCache: false)

    guard let favorites = favorites, favorites.isEmpty else {
      return []
    }

    return favorites.compactMap { favorite in
      let stop = vgn.getStop(id: favorite.stopId)

      guard let stop = stop else {
        return nil
      }

      return .init(
        id: stop.id,
        name: stop.name
      )
    }
  }

  func entities(
    matching query: String
  ) async throws -> [FavoriteStopEntity] {
    let vgn = try! await VGN.loadStations(noCache: false)
    return vgn.stops.compactMap { stop in
      if stop.name.lowercased().contains(query) {
        return .init(
          id: stop.id,
          name: stop.name
        )
      }
      return nil
    }
  }
}

struct FavoriteStopEntity: AppEntity {
  static var typeDisplayRepresentation = TypeDisplayRepresentation(
    name: "FavoriteStop"
  )

  var id: Int
  var name: String

  var displayRepresentation: DisplayRepresentation {
    DisplayRepresentation(title: "\(name)")
  }
  static var defaultQuery = FavoriteStopQuery()
}

struct FavoriteWidgetDynamicOptionsProviders {
  struct Station: DynamicOptionsProvider {
    func results() async throws -> [Int] {
      let favorites =
        try? FavoritesBaseStore.shared.load()

      guard let favorites = favorites else {
        return []
      }

      return favorites.map { favorite in
        favorite.stopId
      }
    }
  }
}

struct FavoriteWidgetRefreshIntent: AppIntent {
  static var title: LocalizedStringResource =
    "Refreshes the Widget"
  static var description = IntentDescription(
    "Refreshes the Widget"
  )

  func perform() async throws -> some IntentResult {
    return .result()
  }
}

struct FavoriteWidgetProvider: AppIntentTimelineProvider {
  struct Entry: TimelineEntry {
    let error: WidgetError?
    let date: Date
    let configuration: FavoriteWidgetConfigurationIntent
    let data: [Data]?

    struct Data {
      let favorite: FavoriteV2
      let stop: VGN.Stop
      let departures: [VGN.Stop.Departure]
    }
  }

  func placeholder(in context: Context) -> Entry {
    .init(
      error: nil,
      date: Date(),
      configuration: FavoriteWidgetConfigurationIntent(),
      data: nil
    )
  }

  func snapshot(
    for configuration: FavoriteWidgetConfigurationIntent, in context: Context
  ) async -> Entry {
    .init(
      error: nil,
      date: Date(),
      configuration: configuration,
      data: nil
    )
  }

  func timeline(
    for configuration: FavoriteWidgetConfigurationIntent,
    in context: Context
  ) async -> Timeline<Entry> {
    let vgn = try! await VGN.loadStations(noCache: false)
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
          .init(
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

    return Timeline(
      entries: [
        .init(
          error: nil,
          date: Date(),
          configuration: configuration,
          data: [
            .init(
              favorite: firstFavorite,
              stop: stop,
              departures: departures.filter({ departure in
                firstFavorite.departureIds.contains(departure.id)
              })
            )
          ]
        )
      ], policy: .atEnd)
  }
}

struct FavoriteWidgetEntryView: View {
  var entry: FavoriteWidgetProvider.Entry

  var body: some View {
    VStack(alignment: .leading) {

      if let data = entry.data?.first {

        Text(data.stop.name).textCase(.uppercase).font(.caption)

        ForEach(data.departures) { departureWithTimes in
          DepartureWithTimes(
            count: 2,
            departure: departureWithTimes,
            relative: true
          )
        }
        Spacer()
        HStack {
          Text("last refresh: \(entry.date.formatted(date: .omitted, time: .shortened))").font(
            .caption
          ).foregroundStyle(.secondary)
          Spacer()
          Button(
            intent: FavoriteWidgetRefreshIntent()
          ) {
            Image(
              systemName: "arrow.trianglehead.2.clockwise"
            )
          }.controlSize(.small)
        }
      } else {
        Text("empty")
      }
    }.stretch()
  }
}

struct FavoriteWidget: Widget {
  let kind: String = "FavoriteWidget"

  var body: some WidgetConfiguration {
    AppIntentConfiguration(
      kind: kind,
      intent: FavoriteWidgetConfigurationIntent.self,
      provider: FavoriteWidgetProvider()
    ) {
      entry in
      FavoriteWidgetEntryView(entry: entry)
        .containerBackground(.fill.tertiary, for: .widget)
    }

  }
}

#Preview(as: .systemSmall) {
  FavoriteWidget()
} timeline: {
  FavoriteWidgetProvider.Entry(
    error: nil,
    date: .now,
    configuration:
      FavoriteWidgetConfigurationIntent.init(),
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
