//
//  vgn.swift
//  abfahrt
//
//  Created by Colin Busch on 19.01.25.
//

import CoreLocation
import Foundation

let urlSession: URLSession = .shared
let dateFormatter = ISO8601DateFormatter()

struct VGN: Hashable, Codable {
  let stops: [Stop]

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
        name: "Hauptbahnhof",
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
        let Besetzgrad: String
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
    }

    struct Departure: Hashable, Codable, Identifiable {
      var id: String
      let name: String
      let directionType: DirectionType
      let times: [DepartureTime]
      let product: Product

      func getShouldDisplayDirectionInTimes(_ count: Int) -> Bool {
        let uniqeDirections = Array(
          Set(
            self.times.prefix(3).map { time in return time.direction }
          )
        )
        return uniqeDirections.count > 1
      }

      func formatDirections() -> String {

        let uniqeDirections = Array(
          Set(
            self.times.map { time in return time.direction }
          )
        )
        return uniqeDirections.joined(separator: "/")

      }

      static func sampleDeparture() -> Departure {
        return .init(
          id: "sample",
          name: "U2",
          directionType: .Outbound,
          times: [
            .init(time: Date.now, direction: "Flughafen", delayInMinutes: nil),
            .init(time: Date.now + 5, direction: "Ziegelstein", delayInMinutes: nil),
            .init(time: Date.now + 10, direction: "Flughafen", delayInMinutes: nil),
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

        return DepartureAtTime(
          name: abfahrt.Linienname,
          directionType: abfahrt.Richtung,
          time: DepartureTime(
            time: time,
            direction: abfahrt.Richtungstext,
            /// TODO should be null if times are same
            delayInMinutes: time.distance(to: timeWithDelay)
          ),
          product: try Product.fromString(string: abfahrt.Produkt)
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
          product: deps[0].product
        )

      }
    }

    func loadDepartures() async throws -> [Departure] {
      return try await VGN.Stop.loadDeparturesForStopId(id: self.id)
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

  static func loadStations() async throws -> VGN {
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

    return VGN(stops: stops)
  }

  static func loadDeparturesForStopsNew(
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

  static func loadDeparturesForStops(
    stops: [VGN.Stop]
  ) async -> [Int: Loadable<[VGN.Stop.Departure]>] {
    print(
      "load for \(stops.count): \(stops.map{stop in stop.id.formatted()}.joined(separator: ", "))"
    )
    return await withTaskGroup(
      of: (
        stopId: Int,
        departures: Loadable<[VGN.Stop.Departure]>
      ).self
    ) {
      group in
      for stop in stops {
        group.addTask {
          do {
            let departures = try await stop.loadDepartures()
            return (stopId: stop.id, departures: Loadable.loaded(departures))
          } catch {
            return (stopId: stop.id, departures: Loadable.failed(.unknown(error)))
          }
        }
      }

      var departuresByStopId = [Int: Loadable<[VGN.Stop.Departure]>]()

      for await (stopId, departures) in group {
        departuresByStopId[stopId] = departures
      }

      return departuresByStopId
    }
  }

}
