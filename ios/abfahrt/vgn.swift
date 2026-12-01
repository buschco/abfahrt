//
//  vgn.swift
//  abfahrt
//
//  Created by Colin Busch on 19.01.25.
//

import CoreLocation
import Foundation
import SwiftUI
import WidgetKit

let urlSession: URLSession = .shared
let dateFormatter = ISO8601DateFormatter()

class VGN {
  let stops: [Stop]
  init() {
    let nextStops = DiskCache.loadFast(
      key: "all-stops"
    ) {
      try await VGN.loadStops()
    }

    self.stops = nextStops ?? []
  }

  init(forceFetch: Bool) async throws {
    let nextStops = try await DiskCache.load(
      key: "all-stops",
      mode: [.noCache]
    ) {
      try await VGN.loadStops()
    }

    self.stops = nextStops
  }

  enum Product: String, Hashable, CaseIterable, Codable, Identifiable {
    var id: String {
      self.rawValue
    }

    case Bus, RBahn, Tram, Subway, SBahn

    func toSFSymbol() -> String {
      switch self {
      case .Bus: return "bus.fill"
      case .RBahn: return "lightrail.fill"
      case .SBahn: return "tram.fill"
      case .Tram: return "cablecar.fill"
      case .Subway: return "tram.fill.tunnel"
      }
    }

    static func fromString(string: String) throws -> Self {
      switch string {
      case "Bus": return .Bus
      case "SBahn": return .SBahn
      case "Tram": return .Tram
      case "UBahn": return .Subway
      case "RBahn": return .RBahn
      default: throw MyError.runtimeError("unknown product \(string)")
      }
    }
  }

  struct Stop: Hashable, Codable, Identifiable {
    let id: Int
    let name: String
    let codableLocation: Location?
    let products: [Product]

    static func sampleStop() -> Stop {
      return .init(
        id: 510,
        name: "Nürnberg Hauptbahnhof",
        codableLocation: nil,
        products: [
          .Bus, .RBahn, .Subway, .Tram, .SBahn,
        ]
      )
    }

    struct Location: Hashable, Codable {
      let longitude: Double
      let latitude: Double
    }

    struct DeparturesResponse: Decodable {
      let Abfahrten: [Abfahrt]
      struct Abfahrt: Decodable {
        let Linienname: String
        let Richtungstext: String
        let Richtung: String
        let AbfahrtszeitSoll: String
        let AbfahrtszeitIst: String
        let Produkt: String
        let Fahrzeugnummer: String?
        let HaltesteigText: String
      }
    }

    struct DepartureTime: Hashable, Codable, Identifiable {
      var id: String {
        self.time.ISO8601Format()
      }
      let time: Date
      let direction: String
      let delayInMinutes: TimeInterval?
      let airConditioned: Bool?
    }

    struct Departure: Hashable, Codable, Identifiable {
      var id: String
      let name: String
      let directionType: DirectionType
      let times: [DepartureTime]
      let product: Product

      func color() -> Color {
        if name == "U3" {
          return .init(red: 80 / 255, green: 179 / 255, blue: 168 / 255)
        }
        if name == "U1" {
          return .init(red: 22 / 255, green: 93 / 255, blue: 154 / 255)
        }

        if name == "U2" {
          return .init(red: 214 / 255, green: 48 / 255, blue: 35 / 255)
        }

        if name.starts(with: "S") {
          return .init(red: 125 / 255, green: 159 / 255, blue: 105 / 255)
        }

        if name.starts(with: "R") {
          return .init(red: 62 / 255, green: 165 / 255, blue: 134 / 255)
        }

        if name.starts(with: "R") {
          return .init(red: 62 / 255, green: 165 / 255, blue: 134 / 255)
        }

        if name == "4" {
          return .init(red: 231 / 255, green: 139 / 255, blue: 144 / 255)
        }

        if name == "5" {
          return .init(red: 142 / 255, green: 82 / 255, blue: 146 / 255)
        }

        if name == "6" {
          return .init(red: 252 / 255, green: 212 / 255, blue: 69 / 255)
        }

        if name == "7" {
          return .init(red: 165 / 255, green: 174 / 255, blue: 213 / 255)
        }

        if name == "8" {
          return .init(red: 58 / 255, green: 175 / 255, blue: 230 / 255)
        }

        if name == "10" {
          return .init(red: 191 / 255, green: 90 / 255, blue: 131 / 255)
        }

        if name == "11" {
          return .init(red: 235 / 255, green: 152 / 255, blue: 79 / 255)
        }

        return .red
      }

      struct TimesFilteredByDate {
        let times: [DepartureTime]
        let multipleEndStations: Bool
      }

      func getTimes(
        count: Int, now: Date
      ) -> TimesFilteredByDate {
        print(now)
        let relevantTimes = self.times.filter { time in
          if time.time <= now {
            return false
          }
          return true
        }.prefix(count)

        let uniqeDirections = Array(
          Set(
            relevantTimes.map { time in return time.direction }
          )
        )
        return .init(
          times: Array(relevantTimes),
          multipleEndStations: uniqeDirections.count > 1
        )

      }

      func formatDirections() -> String {

        let uniqeDirections = Array(
          Set(
            self.times.map { time in return time.direction }
          )
        )
        return uniqeDirections.joined(separator: "/")
      }

      enum SampleDepartureType {
        case u3

      }

      static func sampleDeparture() -> Departure {
        return .init(
          id: "u2-outbound",
          name: "U2",
          directionType: .Outbound,
          times: [
            .init(
              time: Date.now + 75,
              direction: "Flughafen",
              delayInMinutes: nil,
              airConditioned: nil
            ),
            .init(
              time: Date.now + 5000,
              direction: "Ziegelstein",
              delayInMinutes: nil,
              airConditioned: nil
            ),
            .init(
              time: Date.now + 10000,
              direction: "Flughafen",
              delayInMinutes: nil,
              airConditioned: nil
            ),
          ],
          product: .Subway

        )
      }

      static func sampleDepartureCableCar() -> Departure {
        return .init(
          id: "8-outbound",
          name: "8",
          directionType: .Outbound,
          times: [
            .init(
              time: Date.now + 75,
              direction: "Erlenstegen",
              delayInMinutes: nil,
              airConditioned: true
            ),
            .init(
              time: Date.now + 5000,
              direction: "Erlenstegen",
              delayInMinutes: nil,
              airConditioned: true
            ),
            .init(
              time: Date.now + 10000,
              direction: "Erlenstegen",
              delayInMinutes: nil,
              airConditioned: nil
            ),
          ],
          product: .Tram

        )
      }

      static func sampleDeparture(_ type: SampleDepartureType) -> Departure {
        return .init(
          id: "u3-outbound",
          name: "U3",
          directionType: .Outbound,
          times: [
            .init(
              time: Date.now + 3000,
              direction: "Nordwestring",
              delayInMinutes: nil,
              airConditioned: nil
            ),
            .init(
              time: Date.now + 8000,
              direction: "Nordwestring",
              delayInMinutes: nil,
              airConditioned: nil
            ),
            .init(
              time: Date.now + 14000,
              direction: "Nordwestring",
              delayInMinutes: nil,
              airConditioned: nil
            ),
          ],
          product: .Subway

        )
      }

    }

    enum DirectionType: Hashable, Codable {
      case Inbound, Outbound, Unknown
      static func fromString(str: String) -> Self {

        if str == "Richtung1" {
          return .Inbound
        }

        if str == "Richtung2" {
          return .Outbound
        }

        print("\(str) is a unknown direction type")
        return .Unknown
      }
      func toString() -> String {
        switch self {
        case .Inbound: return "Einwärts"
        case .Outbound: return "Auswärts"
        case .Unknown: return "Richtung"
        }
      }
    }

    struct DepartureAtTime: Decodable {
      let name: String
      let directionType: String
      let time: DepartureTime
      let product: Product
    }

    static func loadDeparturesForStopId(id: Int) async throws -> [Departure] {
      let departuresRequest = URLRequest(
        url: URL(
          string:
            "https://start.vag.de/dm/api/v1/abfahrten/VGN/\(id)?timespan=60&limitcount=100"
        )!
      )

      let (departuresResult, _) = try await urlSession.data(for: departuresRequest)

      let departuresAtTime = try JSONDecoder().decode(
        DeparturesResponse.self, from: departuresResult
      ).Abfahrten.map { abfahrt in
        let time = dateFormatter.date(from: abfahrt.AbfahrtszeitSoll)!
        let timeWithDelay = dateFormatter.date(from: abfahrt.AbfahrtszeitIst)!
        let product = try Product.fromString(string: abfahrt.Produkt)

        var airConditioned: Bool? = nil

        if product == .Tram {
          if let fahrzeugnummer = abfahrt.Fahrzeugnummer,
            let fahrzeugnummerInt = Int(fahrzeugnummer)
          {
            airConditioned = 2001...2026 ~= fahrzeugnummerInt
          }
        }

        return DepartureAtTime(
          name: abfahrt.Linienname,
          directionType: abfahrt.Richtung,
          time: DepartureTime(
            time: time,
            direction: abfahrt.Richtungstext,
            /// TODO should be null if times are same
            delayInMinutes: time.distance(to: timeWithDelay),
            airConditioned: airConditioned
          ),
          product: product
        )
      }

      let timesByDepartureId = Dictionary(
        grouping: departuresAtTime,
        by: {
          departure in
          return "\(departure.name)-\(departure.directionType)"
        }
      )

      return timesByDepartureId.map {
        (id, deps) in

        return Departure(
          id: id,
          name: deps[0].name,
          directionType: DirectionType.fromString(str: deps[0].directionType),
          times: deps.map { departure in
            departure.time
          },
          product: deps[0].product,
        )

      }
    }

    func loadDepartures() async throws -> [Departure] {
      return try await VGN.Stop.loadDeparturesForStopId(id: self.id)
    }

    /// Distance in meters, `.infinity` if the stop has no position.
    func distance(from location: CLLocation) -> CLLocationDistance {
      getPosition().map { location.distance(from: $0) } ?? .infinity
    }

    func getPosition() -> CLLocation? {
      if let location = self.codableLocation {
        return CLLocation(
          latitude: location.latitude,
          longitude: location.longitude
        )
      } else {
        return nil
      }
    }
  }

  struct HaltestellenResponse: Decodable {
    let Haltestellen: [Haltestelle]

    struct Haltestelle: Decodable {
      /** eg `"Nürnberg Hauptbahnhof (Nürnberg)"` */
      let Haltestellenname: String
      let VGNKennung: Int
      let Longitude: Double?
      let Latitude: Double?
      /** eg `"Bus,Tram,UBahn"` */
      let Produkte: String?
    }
  }

  func getStop(id: Int) -> Stop? {
    return stops.first(where: { stop in stop.id == id })
  }

  /*
  static func refreshStations() async throws -> VGN {
  return try await DiskCache.load(
      key: "all-stops",
      mode: [.noCache]
  ) {
      return try await loadStops()
  }
  }
  */

  /// Sorts stops by distance to `userLocation`, stops without a position last.
  func sortStops(
    stops: [Stop],
    by userLocation: CLLocation
  ) -> [Stop] {
    stops.sorted { stop1, stop2 in
      stop1.distance(from: userLocation) < stop2.distance(from: userLocation)
    }
  }

  private static func loadStops() async throws -> [Stop] {
    let stopsRequest = URLRequest(
      url: URL(string: "https://start.vag.de/dm/api/haltestellen.json/vgn")!
    )
    let (stopsResult, _) = try await urlSession.data(for: stopsRequest)

    let stops = try JSONDecoder().decode(
      HaltestellenResponse.self, from: stopsResult
    ).Haltestellen.map { haltestelle in

      var codableLocation: Stop.Location? = nil
      if let latitude = haltestelle.Latitude,
        let longitude = haltestelle.Longitude
      {
        codableLocation = Stop.Location(longitude: longitude, latitude: latitude)
      }

      return Stop(
        id: haltestelle.VGNKennung,
        name: haltestelle.Haltestellenname.replacingOccurrences(of: "(Nürnberg)", with: ""),
        codableLocation: codableLocation,
        products: haltestelle.Produkte?.split(separator: ",").map { haltestelleProdukt in
          return try! Product.fromString(string: String(haltestelleProdukt))
        }.compactMap { $0 } ?? []
      )
    }

    print("loaded \(stops.count) stations")

    return stops
  }

  static func loadDeparturesForStops(
    stopIds: [Int]
  ) async -> [Int: [VGN.Stop.Departure]] {
    print(
      "load for \(stopIds.count): \(stopIds.map{stopId in stopId.formatted()}.joined(separator: ", "))"
    )
    return await withTaskGroup(
      of: (
        stopId: Int,
        departures: [VGN.Stop.Departure]
      ).self
    ) {
      group in
      for stopId in stopIds {
        group.addTask {
          do {
            let departures = try await VGN.Stop.loadDeparturesForStopId(id: stopId)
            return (stopId: stopId, departures: departures)
          } catch {
            return (stopId: stopId, departures: [])
          }
        }
      }

      var departuresByStopId = [Int: [VGN.Stop.Departure]]()

      for await (stopId, departures) in group {
        departuresByStopId[stopId] = departures
      }

      return departuresByStopId
    }
  }
}
