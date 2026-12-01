//
//  LocationProvider.swift
//  abfahrt
//
//  Shared between the app and the widget extension.
//

import Combine
import CoreLocation
import Foundation

/// One-shot location lookup on top of `CLLocationManager`.
///
/// `CLLocationManager` delivers delegate callbacks on the thread it was
/// created on, so this class lives on the main actor.
@MainActor
final class LocationProvider: NSObject, CLLocationManagerDelegate {
  private let manager = CLLocationManager()
  private var locationContinuation: CheckedContinuation<CLLocation?, Never>?
  private var authorizationContinuation: CheckedContinuation<Void, Never>?

  /// A cached fix younger than this is good enough to pick a stop.
  private let maxCachedAge: TimeInterval = 5 * 60

  override init() {
    super.init()
    manager.delegate = self
    manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
  }

  /// Asks for "when in use" permission if the user has not decided yet.
  /// Only works from the app – widgets can not prompt.
  func requestAuthorization() async {
    guard manager.authorizationStatus == .notDetermined else { return }

    await withCheckedContinuation { continuation in
      authorizationContinuation = continuation
      manager.requestWhenInUseAuthorization()
    }
  }

  /// Returns the current location, or `nil` if not authorized, failed or
  /// timed out.
  /// - Parameter forWidget: use the widget specific authorization check.
  func requestLocation(
    forWidget: Bool = false,
    timeout: TimeInterval = 10
  ) async -> CLLocation? {
    let authorized =
      forWidget
      ? manager.isAuthorizedForWidgetUpdates
      : [.authorizedWhenInUse, .authorizedAlways].contains(manager.authorizationStatus)

    guard authorized else { return nil }

    if let cached = manager.location,
      -cached.timestamp.timeIntervalSinceNow < maxCachedAge
    {
      return cached
    }

    // only one request at a time
    if locationContinuation != nil { return manager.location }

    return await withCheckedContinuation { continuation in
      locationContinuation = continuation
      manager.requestLocation()

      Task { @MainActor [weak self] in
        try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
        self?.finishLocation(with: self?.manager.location)
      }
    }
  }

  private func finishLocation(with location: CLLocation?) {
    guard let continuation = locationContinuation else { return }
    locationContinuation = nil
    continuation.resume(returning: location)
  }

  nonisolated func locationManager(
    _ manager: CLLocationManager,
    didUpdateLocations locations: [CLLocation]
  ) {
    let location = locations.last
    Task { @MainActor in
      self.finishLocation(with: location)
    }
  }

  nonisolated func locationManager(
    _ manager: CLLocationManager,
    didFailWithError error: Error
  ) {
    Task { @MainActor in
      self.finishLocation(with: nil)
    }
  }

  nonisolated func locationManagerDidChangeAuthorization(
    _ manager: CLLocationManager
  ) {
    let status = manager.authorizationStatus
    Task { @MainActor in
      // called once right after creating the manager, ignore until decided
      guard status != .notDetermined,
        let continuation = self.authorizationContinuation
      else { return }
      self.authorizationContinuation = nil
      continuation.resume()
    }
  }
}

/// App side state: the last known user location.
@MainActor
final class LocationStore: ObservableObject {
  @Published private(set) var location: CLLocation?

  private let provider = LocationProvider()

  func refresh() async {
    await provider.requestAuthorization()
    if let location = await provider.requestLocation() {
      self.location = location
    }
  }
}
