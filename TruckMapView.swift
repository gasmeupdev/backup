import SwiftUI
import MapKit
import Combine

struct TruckMapView: View {
    @StateObject private var viewModel = TruckMapViewModel()
    @State private var region: MKCoordinateRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 40.4406, longitude: -79.9959), // default
        span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
    )

    // Destination = service location coordinate for this refill
    let destinationCoordinate: CLLocationCoordinate2D?

    // Timer to refresh every few seconds
    private let timer = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    struct MapPin: Identifiable {
        let id = UUID()
        let title: String
        let coordinate: CLLocationCoordinate2D
    }

    private var pins: [MapPin] {
        var items: [MapPin] = []

        if let truck = viewModel.truckCoordinate {
            items.append(MapPin(title: "Truck", coordinate: truck))
        }

        if let dest = destinationCoordinate {
            items.append(MapPin(title: "Destination", coordinate: dest))
        }

        return items
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Map(coordinateRegion: $region, annotationItems: pins) { item in
                MapAnnotation(coordinate: item.coordinate) {
                    if item.title == "Truck" {
                        // Little blue pickup-truck-style icon
                        Image(systemName: "car.fill") // swap to a custom asset name later if you want
                            .font(.title2)
                            .foregroundColor(.blue)
                            .shadow(radius: 2)
                    } else {
                        // Destination: small green dot
                        Image(systemName: "mappin.and.ellipse")
                                .font(.system(size: 40))
                                .foregroundColor(.green)
                                .shadow(radius: 3)
                    }
                }
            }
            .frame(height: 250)
            .cornerRadius(12)
            .onAppear {
                viewModel.fetchLatestLocation()
                updateRegion()
            }
            .onReceive(timer) { _ in
                viewModel.fetchLatestLocation()
                updateRegion()
            }

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
            } else if let updated = viewModel.lastUpdated {
                Text("Last updated: \(updated.formatted(date: .omitted, time: .standard))")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    private func updateRegion() {
        // Center the map around the truck if available, else destination.
        if let truck = viewModel.truckCoordinate {
            region.center = truck
        } else if let dest = destinationCoordinate {
            region.center = dest
        }
    }
}
