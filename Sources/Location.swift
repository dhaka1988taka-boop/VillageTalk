import Foundation
import CoreLocation

/// GPS works without internet: the phone only listens to the satellites.
final class Location: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let m = CLLocationManager()
    private var done: ((CLLocation?) -> Void)?
    override init() { super.init(); m.delegate = self; m.desiredAccuracy = kCLLocationAccuracyBest }
    func once(_ f: @escaping (CLLocation?) -> Void) {
        done = f
        m.requestWhenInUseAuthorization()
        m.requestLocation()
    }
    func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) { done?(l.last); done = nil }
    func locationManager(_ m: CLLocationManager, didFailWithError e: Error) { done?(nil); done = nil }
}
