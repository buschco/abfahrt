//
//  vgn.swift
//  abfahrt
//
//  Created by Colin Busch on 19.01.25.
//

import CoreLocation
import Foundation

let urlSession: URLSession = .shared

struct VGN: Codable {
    let stops: [Stop]

    struct Stop: Codable, Identifiable {
        let id: Int
        let name: String
        let codableLocation: CodableLocation?
        let products: [Product]

        struct CodableLocation: Codable {
            let longitude: Double
            let latitude: Double
        }

        enum Product: Codable {
            case Bus, Tram, Subway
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

    static func load() async throws -> VGN {
        let stopsRequest = URLRequest(
            url: URL(string: "https://start.vag.de/dm/api/haltestellen.json/vgn")!
        )
        let (stopsResult, _) = try await urlSession.data(for: stopsRequest)

        let stops = try JSONDecoder().decode(
            HaltestellenResponse.self, from: stopsResult
        ).Haltestellen.map { haltestelle in

            var codableLocation: Stop.CodableLocation? = nil
            if let latitude = haltestelle.Latitude,
                let longitude = haltestelle.Longitude
            {
                codableLocation = Stop.CodableLocation(longitude: longitude, latitude: latitude)
            }

            return Stop(
                id: haltestelle.VGNKennung,
                name: haltestelle.Haltestellenname,
                codableLocation: codableLocation,
                products: haltestelle.Produkte?.split(separator: ",").map { haltestelleProdukt in
                    switch String(haltestelleProdukt) {
                    case "Bus": return .Bus
                    case "Tram": return .Tram
                    case "UBahn": return .Subway
                    default: return nil
                    }
                }.compactMap { $0 } ?? []
            )
        }

        return VGN(stops: stops)
    }
}
