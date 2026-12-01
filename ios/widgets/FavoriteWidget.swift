//
//  widgets.swift
//  widgets
//
//  Created by Colin Busch on 16.11.25.
//

import AppIntents
import CoreLocation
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
    "Favorite Widget Settings"
  }

  @Parameter(title: "Use Location", default: true)
  var location: Bool

  @Parameter(
    title: "Station",
    optionsProvider:
      FavoriteWidgetDynamicOptionsProviders.Station(),
  )
  var stop: FavoriteStopEntity?

  static var parameterSummary: some ParameterSummary {
    When(\.$location, .equalTo, true) {
      Summary {
        \.$location
      }
    } otherwise: {
      Summary {
        \.$location
        \.$stop
      }
    }
  }
}

struct FavoriteStopQuery: EntityQuery {
  func entities(
    for identifiers: [Int]
  ) async throws -> [FavoriteStopEntity] {
    let vgn = VGN()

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
    let vgn = VGN()

    guard
      let favorites = favorites,
      favorites.isEmpty == false
    else {
      return []
    }
    var seen = Set<Int>()

    return favorites.compactMap { favorite in
      let stop = vgn.getStop(id: favorite.stopId)

      guard let stop = stop else {
        return nil
      }

      if seen.contains(stop.id) {
        return nil
      }
      seen.insert(stop.id)

      return .init(
        id: stop.id,
        name: stop.name
      )
    }
  }

  func entities(
    matching query: String
  ) async throws -> [FavoriteStopEntity] {
    let vgn = VGN()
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
  static var typeDisplayRepresentation =
    TypeDisplayRepresentation(
      name: "Station"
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

enum Errorable<Data> {
  case loaded(Data)
  case failed(WidgetError)
}

struct FavoriteWidgetProvider: AppIntentTimelineProvider {
  struct Entry: TimelineEntry {
    let date: Date
    let configuration: FavoriteWidgetConfigurationIntent
    let data: Errorable<Data>

    struct DepartureAndTime: Hashable, Codable, Identifiable {

      var id: String {
        self.time.time.ISO8601Format()
      }
      let departure: VGN.Stop.Departure
      let time: VGN.Stop.DepartureTime
    }

    struct Data {
      let stop: VGN.Stop
      let departureAndTimes: [DepartureAndTime]
      let singleDeparture: VGN.Stop.Departure?
      /// stop was picked because it is the nearest favorite
      var nearby: Bool = false
    }

    static func sampleEntry(
      _ departures: [VGN.Stop.Departure]
    ) -> Entry {
      let stop = VGN.Stop.sampleStop()
      let (departureAndTimes, singleDeparture) = mergeDepartures(
        departures: departures,
        favorites: departures.map { departure in
          Favorite(
            stopId: stop.id,
            departureId: departure.id
          )
        }
      )
      return .init(
        date: Date(),
        configuration: FavoriteWidgetConfigurationIntent(),
        data: .loaded(
          .init(
            stop: stop,
            departureAndTimes: departureAndTimes,
            singleDeparture: singleDeparture
          )
        ),

      )
    }
  }

  func placeholder(in context: Context) -> Entry {
    return .sampleEntry([.sampleDeparture()])
  }

  func snapshot(
    for configuration: FavoriteWidgetConfigurationIntent, in context: Context
  ) async -> Entry {
    return .sampleEntry([.sampleDeparture()])
  }

  static func mergeDepartures(
    departures: [VGN.Stop.Departure],
    favorites: [Favorite]
  ) -> (
    [Entry.DepartureAndTime], VGN.Stop.Departure?
  ) {
    var seen = Set<String>()

    let relevantDepartures =
      departures
      .filter { departure in
        favorites.contains(where: { favorite in
          favorite.departureId == departure.id
        })
      }

    let sorted =
      relevantDepartures.filter { departure in
        if seen.contains(departure.id) {
          return false
        }
        seen.insert(departure.id)
        return true
      }
      .flatMap { departure in
        departure.times.map { time in
          Entry.DepartureAndTime(
            departure: departure,
            time: time
          )
        }
      }.sorted { a, b in
        a.time.time < b.time.time
      }

    let singleDeparture = seen.count == 1 ? relevantDepartures.first : nil
    return (sorted, singleDeparture)
  }

  func timeline(
    for configuration: FavoriteWidgetConfigurationIntent,
    in context: Context
  ) async -> Timeline<Entry> {
    let favorites = (try? FavoritesBaseStore.shared.load()) ?? []
    let vgn = VGN()

    var nearestStopId: Int? = nil

    if configuration.location,
      let location = await LocationProvider().requestLocation(forWidget: true)
    {
      let favoriteStops = Set(favorites.map(\.stopId))
        .compactMap { stopId in vgn.getStop(id: stopId) }

      // ignore stops without a known position
      nearestStopId =
        vgn.sortStops(stops: favoriteStops, by: location)
        .first { stop in stop.distance(from: location).isFinite }?
        .id
    }

    // fall back to the configured stop if location is off or unavailable
    let stopId =
      nearestStopId ?? configuration.stop?.id ?? favorites.first?.stopId

    guard let stopId = stopId else {
      return Timeline(entries: [], policy: .atEnd)
    }

    let favoritesWithWantedStopId =
      favorites.filter { favorite in
        favorite.stopId == stopId
      }

    guard !favoritesWithWantedStopId.isEmpty else {
      return Timeline(entries: [], policy: .atEnd)
    }

    let departuresByStopId =
      await VGN.loadDeparturesForStops(
        stopIds: [stopId]
      )

    let stop = vgn.getStop(id: stopId)

    guard let stop = stop else {
      return Timeline(
        entries: [
          .init(
            date: Date(),
            configuration: configuration,
            data: .failed(.stopNotFound("stop with id \(stopId) was not found"))
          )
        ], policy: .never)
    }

    let departures = departuresByStopId[stopId]

    guard let departures = departures else {
      return Timeline(entries: [], policy: .atEnd)
    }

    let (mixedDepartureTimes, singleDeparture) = FavoriteWidgetProvider.mergeDepartures(
      departures: departures,
      favorites: favorites.filter { favorite in
        favorite.stopId == stopId
      }
    )

    return Timeline(
      entries:
        mixedDepartureTimes
        .enumerated()
        .compactMap { index, departureAndTime in
          var date = Date()

          if index > 0 {
            date = mixedDepartureTimes[index - 1].time.time
          }

          return .init(
            date: date,
            configuration: configuration,
            data: .loaded(
              .init(
                stop: stop,
                departureAndTimes: mixedDepartureTimes.compactMap { anotherTime in
                  if anotherTime.time.time <= date {
                    return nil
                  }
                  return anotherTime
                },
                singleDeparture: singleDeparture,
                nearby: nearestStopId != nil
              )
            )
          )
        },
      // re-check the location regularly, the user might have moved
      policy: configuration.location
        ? .after(Date().addingTimeInterval(15 * 60))
        : .atEnd)
  }
}

struct FavoriteWidgetEntryView: View {
  var entry: FavoriteWidgetProvider.Entry

  var body: some View {
    VStack(alignment: .leading) {

      switch entry.data {
      case .loaded(let data):
        if let singleDeparture = data.singleDeparture {
          Single(
            singleDeparture: singleDeparture,
            departureAndTimes: data.departureAndTimes,
            stop: data.stop,
            nearby: data.nearby,
            date: entry.date
          )
        } else {
          Multi(
            departureAndTimes: data.departureAndTimes,
            stop: data.stop,
            nearby: data.nearby,
            date: entry.date
          )
        }
      case .failed(let error):
        switch error {
        case .stopNotFound(let message):
          Text(message)
          Button(
            "Retry",
            intent: FavoriteWidgetRefreshIntent()
          ).controlSize(.mini)

        case .unknown(let error):
          Text(error.localizedDescription)
          Button(
            "Retry",
            intent: FavoriteWidgetRefreshIntent()
          ).controlSize(.mini)
        }
      }
    }.stretch()
  }
}

struct Single: View {
  let singleDeparture: VGN.Stop.Departure
  let departureAndTimes: [FavoriteWidgetProvider.Entry.DepartureAndTime]
  let stop: VGN.Stop
  var nearby: Bool = false
  let date: Date

  var body: some View {
    HStack {
      Text(singleDeparture.name)
        .bold()
        .foregroundColor(.white)
        .padding(.horizontal, 5)
        .padding(.vertical, 2)
        .background(singleDeparture.color())
        .cornerRadius(5)
      StopName(stop: stop, nearby: nearby)
    }
    Spacer()
    VStack(alignment: .leading, spacing: 2) {
      VStack(alignment: .leading, spacing: 2) {
        ForEach(departureAndTimes.prefix(2)) { time in
          HStack(spacing: 3) {
            VStack(alignment: .leading) {
              Text("in \(time.time.time, style: .relative)")
                .font(.footnote)
              Text("to \(time.time.direction)")
                .foregroundStyle(.secondary).font(.caption)
            }
            if time.time.airConditioned == true {
              Image(systemName: "snowflake")
                .foregroundStyle(.blue)
            }
          }
        }
      }
    }

    Spacer()
    HStack {
      Text("last refresh: \(date.formatted(date: .omitted, time: .shortened))").font(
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
  }
}

struct Multi: View {
  let departureAndTimes: [FavoriteWidgetProvider.Entry.DepartureAndTime]
  let stop: VGN.Stop
  var nearby: Bool = false
  let date: Date

  var body: some View {
    HStack {
      StopName(stop: stop, nearby: nearby)
    }
    Spacer()

    VStack(alignment: .leading, spacing: 2) {
      ForEach(departureAndTimes.prefix(2)) { time in
        HStack {
          VStack(alignment: .leading, spacing: 1) {
            HStack(alignment: .center, spacing: 5) {
              Text(time.departure.name)
                .bold()
                .font(.caption)
                .foregroundColor(.white)
                .padding(.horizontal, 3)
                .padding(.vertical, 1)
                .background(
                  time.departure.color()
                )
                .cornerRadius(5)
              Text("in \(time.time.time, style: .relative)")
                .font(.footnote)
            }
            Text("to \(time.time.direction)")
              .foregroundStyle(.secondary).font(.caption)
          }
          if time.time.airConditioned == true {
            Image(systemName: "snowflake")
              .foregroundStyle(.blue)
          }
        }
      }
    }

    Spacer()
    HStack {
      Text("last refresh: \(date.formatted(date: .omitted, time: .shortened))").font(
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
  }
}

struct StopName: View {
  let stop: VGN.Stop
  let nearby: Bool

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 2) {
      if nearby {
        Image(systemName: "location.fill")
          .font(.caption2)
          .foregroundStyle(.secondary)
      }
      Text(stop.name)
        .font(.footnote)
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
    }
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
  FavoriteWidgetProvider.Entry.sampleEntry([.sampleDeparture()])
}

#Preview(as: .systemSmall) {
  FavoriteWidget()
} timeline: {
  FavoriteWidgetProvider.Entry.sampleEntry(
    [.sampleDeparture(), .sampleDeparture(.u3)]
  )
}

#Preview(as: .systemSmall) {
  FavoriteWidget()
} timeline: {
  FavoriteWidgetProvider.Entry.init(
    date: Date(), configuration: .init(), data: .failed(.stopNotFound("Stop with id 123 not found"))
  )
}

#Preview(as: .systemSmall) {
  FavoriteWidget()
} timeline: {
  FavoriteWidgetProvider.Entry.sampleEntry(
    [.sampleDepartureCableCar(), .sampleDeparture(.u3)]
  )
}

#Preview(as: .systemSmall) {
  FavoriteWidget()
} timeline: {
  FavoriteWidgetProvider.Entry.sampleEntry([.sampleDepartureCableCar()])
}
