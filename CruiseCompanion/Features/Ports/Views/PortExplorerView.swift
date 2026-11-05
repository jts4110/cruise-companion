import SwiftUI
import MapKit

struct PortExplorerView: View {
    let port: Port
    @State private var viewModel: NearbyPlacesViewModel
    @State private var position: MapCameraPosition
    @State private var selectedPlace: NearbyPlace?

    init(port: Port) {
        self.port = port
        _viewModel = State(initialValue: NearbyPlacesViewModel(port: port))
        _position = State(initialValue: .region(MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: port.latitude, longitude: port.longitude),
            span: MKCoordinateSpan(latitudeDelta: 0.03, longitudeDelta: 0.03)
        )))
    }

    var body: some View {
        Map(position: $position, selection: $selectedPlace) {
            Marker(port.name, systemImage: "ferry.fill", coordinate: viewModel.portCoordinate)
                .tint(.blue)

            ForEach(viewModel.places) { place in
                Marker(place.name, systemImage: viewModel.category.symbol, coordinate: place.coordinate)
                    .tag(place)
            }
        }
        // Only our pins are tappable, so hide Apple's built-in labels to avoid dead taps
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .onMapCameraChange(frequency: .onEnd) { context in
            viewModel.cameraMoved(to: context.region)
        }
        .safeAreaInset(edge: .top) {
            VStack(spacing: 8) {
                categoryChips
                statusRow
            }
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)
        }
        .safeAreaInset(edge: .bottom) {
            if let place = selectedPlace {
                PlaceCard(place: place) { selectedPlace = nil }
            }
        }
        .navigationTitle("Around \(port.name)")
        .navigationBarTitleDisplayMode(.inline)
        .task { await viewModel.search(at: viewModel.portCoordinate) }
        .onChange(of: viewModel.category) { _, _ in
            selectedPlace = nil
            Task { await viewModel.search() }
        }
    }

    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(NearbyPlaceCategory.allCases) { category in
                    let isSelected = viewModel.category == category
                    Button {
                        viewModel.category = category
                    } label: {
                        Label(category.title, systemImage: category.symbol)
                            .font(.subheadline)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(isSelected ? Color.accentColor : Color(.secondarySystemBackground), in: Capsule())
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                    }
                }
            }
            .padding(.horizontal)
        }
    }

    @ViewBuilder
    private var statusRow: some View {
        VStack(spacing: 6) {
            switch viewModel.state {
            case .idle, .loading:
                HStack(spacing: 6) {
                    ProgressView()
                    Text("Searching…")
                }
                .font(.footnote)

            case .error(let error):
                HStack(spacing: 8) {
                    Text(UserFacingError.message(for: error))
                    Button("Retry") { Task { await viewModel.search() } }
                }
                .font(.footnote)

            case .loaded(let places):
                Text(places.isEmpty
                     ? "Nothing found here. Try another category or move the map."
                     : "\(places.count) places. Tap a pin for details.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if viewModel.canSearchHere {
                Button("Search this area") {
                    selectedPlace = nil
                    Task { await viewModel.search() }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
    }
}

struct PlaceCard: View {
    let place: NearbyPlace
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(place.name)
                        .font(.headline)
                    if let address = place.address {
                        Text(address)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    if let phoneURL = place.phoneURL {
                        Link(destination: phoneURL) {
                            Label("Call", systemImage: "phone")
                        }
                    }
                    if let website = place.website {
                        Link(destination: website) {
                            Label("Website", systemImage: "safari")
                        }
                    }
                    Button {
                        place.mapItem.openInMaps()
                    } label: {
                        Label("Details", systemImage: "info.circle")
                    }
                    Button {
                        place.mapItem.openInMaps(launchOptions: [
                            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking
                        ])
                    } label: {
                        Label("Walk there", systemImage: "figure.walk")
                    }
                }
                .font(.subheadline)
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal)
        .padding(.bottom, 8)
    }
}
