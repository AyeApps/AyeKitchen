import CoreLocation
import UIKit

/// Lee la ubicación del teléfono UNA sola vez, al tocar un botón.
/// Sin seguimiento continuo, sin segundo plano y sin guardar nada por su cuenta.
@MainActor
@Observable
final class LocationService: NSObject {
    enum State: Equatable {
        case idle
        case requesting
        case obtained(latitude: Double, longitude: Double)
        case denied
        case failed
    }

    private(set) var state: State = .idle

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    /// Pide el permiso "al usar la app" si falta y luego una sola lectura.
    func requestLocationOnce() {
        switch manager.authorizationStatus {
        case .notDetermined:
            state = .requesting
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            state = .denied
        case .authorizedWhenInUse, .authorizedAlways:
            state = .requesting
            manager.requestLocation()
        @unknown default:
            state = .failed
        }
    }

    /// Vuelve al estado inicial (por ejemplo al quitar el punto).
    func reset() {
        state = .idle
    }

    /// Abre los Ajustes del sistema para esta app.
    func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    #if DEBUG
    /// Solo para vistas previas: fija un estado sin pedir permisos reales.
    func setPreviewState(_ newState: State) {
        state = newState
    }
    #endif
}

extension LocationService: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.handleAuthorization(status)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        let lat = last.coordinate.latitude
        let lon = last.coordinate.longitude
        Task { @MainActor in
            self.state = .obtained(latitude: lat, longitude: lon)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let isDenied = (error as? CLError)?.code == .denied
        Task { @MainActor in
            self.state = isDenied ? .denied : .failed
        }
    }

    private func handleAuthorization(_ status: CLAuthorizationStatus) {
        guard state == .requesting else {
            if status == .denied || status == .restricted { state = .denied }
            return
        }
        switch status {
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            state = .denied
        default:
            break
        }
    }
}
