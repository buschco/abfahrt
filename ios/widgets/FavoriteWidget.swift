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

  @Parameter(title: "Use Location", default: true)
  var location: Bool

  @Parameter(
    title: "Station",
    optionsProvider:
      FavoriteWidgetDynamicOptionsProviders.Station(),
  )
  var stopId: FavoriteStopEntity?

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
    
    guard
      let favorites = favorites,
      favorites.isEmpty == false
    else {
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
    func results() async throws -> [FavoriteStopEntity] {
      return try await FavoriteStopQuery().suggestedEntities()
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
    let data: Data?

    struct Data {
      let favorite: FavoriteV2
      let stop: VGN.Stop
      let times: [VGN.Stop.DepartureTime]
      let departure: VGN.Stop.Departure
    }

    static func smapleEntry() -> Entry {
      let sampleDeparture = VGN.Stop.Departure.sampleDeparture()

      return .init(
        error: nil,
        date: Date(),
        configuration: FavoriteWidgetConfigurationIntent(),
        data: .init(
          favorite: .init(
            stopId: 510, departureIds: ["U2 - Flughafen"]
          ),
          stop: .sampleStop(),
          times: sampleDeparture.times,
          departure: sampleDeparture
        )
      )

    }
  }

  func placeholder(in context: Context) -> Entry {
    return .smapleEntry()
  }

  func snapshot(
    for configuration: FavoriteWidgetConfigurationIntent, in context: Context
  ) async -> Entry {
    return .smapleEntry()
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
            data: nil
          )
        ], policy: .never)
    }

    let departures = departuresByStopId[firstFavorite.stopId]

    guard let departures = departures else {
      return Timeline(entries: [], policy: .atEnd)
    }

    let relevantDepartures = departures.filter({ departure in
      firstFavorite.departureIds.contains(departure.id)
    })

    guard let departure = relevantDepartures.first else {
      return Timeline(entries: [], policy: .atEnd)
    }

    return Timeline(
      entries: departure.times.enumerated().compactMap { index, time in
        var date = Date()

        if index > 0 {
          date = departure.times[index - 1].time
        }

        return .init(
          error: nil,
          date: date,
          configuration: configuration,
          data: .init(
            favorite: firstFavorite,
            stop: stop,
            times: departure.times.compactMap { anotherTime in
              if anotherTime.time <= date {
                return nil
              }
              return anotherTime
            },
            departure: departure
          )
        )
      },
      policy: .atEnd)
  }
}

struct FavoriteWidgetEntryView: View {
  var entry: FavoriteWidgetProvider.Entry

  var body: some View {
    VStack(alignment: .leading) {

      if let data = entry.data {
        HStack {
          Text(data.departure.name)
            .bold()
            .foregroundColor(.white)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(Color.red)
            .cornerRadius(5)
          Text(data.stop.name)
            .font(.footnote)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer()
        VStack(alignment: .leading, spacing: 2) {
          VStack(alignment: .leading, spacing: 2) {
            ForEach(data.times.prefix(2)) { time in

              VStack(alignment: .leading) {
                HStack(spacing: 3) {
                  Text("in \(time.time, style: .relative)")
                    .font(.footnote)
                }
                Text("to \(time.direction)")
                  .foregroundStyle(.secondary).font(.caption)
              }
            }
          }
        }

        Spacer()
        HStack {
          Text("last refresh: \(entry.date.formatted(date: .omitted, time: .shortened))").font(
            .caption2
          ).foregroundStyle(.secondary)
          Spacer()
          Button(
            intent: FavoriteWidgetRefreshIntent()
          ) {
            Image(
              systemName: "arrow.trianglehead.2.clockwise"
            )
          }.controlSize(.mini)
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
  FavoriteWidgetProvider.Entry.smapleEntry()
}
