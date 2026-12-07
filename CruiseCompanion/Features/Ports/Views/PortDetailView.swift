//
//  PortDetailView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/27/26.
//

import SwiftUI
import MapKit

struct PortDetailView: View {
    let initialPort: Port
    let portsViewModel: PortsViewModel
    let access: TripAccess

    @State private var viewModel = PortDetailViewModel()
    @State private var excursionsViewModel: ExcursionsViewModel
    @State private var showEdit = false
    @State private var showAddExcursion = false
    @State private var showExplorer = false
    @State private var isTrackingOnLockScreen = false

    init(port: Port, portsViewModel: PortsViewModel, access: TripAccess) {
        self.initialPort = port
        self.portsViewModel = portsViewModel
        self.access = access
        _excursionsViewModel = State(initialValue: ExcursionsViewModel(port: port))
    }

    // The latest copy of this port, so an edit shows up right away
    private var port: Port {
        portsViewModel.ports.first { $0.id == initialPort.id } ?? initialPort
    }

    private var zone: TimeZone { port.portTimeZone }

    private var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: port.latitude, longitude: port.longitude)
    }

    private var currencyCode: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    var body: some View {
        List {
            hero
                .cardRow(top: 0, bottom: 8, horizontal: 0)

            scheduleCard
                .cardRow()

            forecastCard
                .cardRow()

            excursionsHeader
                .cardRow(top: 14, bottom: 4)

            excursionRows

            if access.canEdit {
                addExcursionButton
                    .cardRow(top: 8, bottom: 6)
            }

            if let notes = port.notes, !notes.isEmpty {
                notesCard(notes)
                    .cardRow(top: 14, bottom: 24)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .animation(.snappy, value: excursionsViewModel.excursions.map(\.id))
        .animation(.default, value: excursionsViewModel.bookedTotal)
        .refreshable {
            await portsViewModel.loadPorts(force: true)
            await viewModel.loadForecast(for: port)
            await excursionsViewModel.load()
        }
        .navigationTitle(port.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if access.canEdit {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Edit") { showEdit = true }
                }
            }
        }
        .navigationDestination(isPresented: $showExplorer) {
            PortExplorerView(port: port)
        }
        // Reloads on first appearance and again whenever the arrival time is edited
        .task(id: port.arrivalAt) { await viewModel.loadForecast(for: port) }
        .task { await excursionsViewModel.load() }
        .onAppear {
            isTrackingOnLockScreen = LiveActivityManager.isTracking(portId: port.id)
        }
        .sheet(isPresented: $showEdit) {
            EditPortView(port: port, portsViewModel: portsViewModel)
        }
        .sheet(isPresented: $showAddExcursion) {
            AddExcursionView(viewModel: excursionsViewModel, port: port)
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(
                get: { excursionsViewModel.actionError != nil },
                set: { if !$0 { excursionsViewModel.actionError = nil } }
            )
        ) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(excursionsViewModel.actionError ?? "")
        }
    }

    // MARK: - Hero

    private var heroSubtitle: String {
        let day = port.arrivalAt.portDayString(in: zone)
        if let country = port.country, !country.isEmpty {
            return "\(country) · \(day)"
        }
        return day
    }

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            Map(initialPosition: .region(MKCoordinateRegion(
                center: coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.06, longitudeDelta: 0.06)
            ))) {
                Marker(port.name, coordinate: coordinate)
            }
            .allowsHitTesting(false)   // a static preview, so it does not fight the list's scrolling
            .accessibilityHidden(true)

            LinearGradient(
                colors: [.clear, .black.opacity(0.7)],
                startPoint: .center,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    if let flag = CountryFlag.emoji(for: port.country) {
                        Text(flag)
                            .font(.largeTitle)
                            .accessibilityHidden(true)
                    }
                    Text(port.name)
                        .font(.largeTitle.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                }
                Text(heroSubtitle)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.92))
            }
            .padding(Theme.Spacing.medium)
        }
        .frame(height: 260)
        .frame(maxWidth: .infinity)
        .clipShape(UnevenRoundedRectangle(cornerRadii: RectangleCornerRadii(bottomLeading: 28, bottomTrailing: 28), style: .continuous))
        .overlay(alignment: .topTrailing) {
            Button {
                showExplorer = true
            } label: {
                Label("Explore", systemImage: "map.fill")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(12)
            .accessibilityLabel("Explore around the port")
        }
    }

    // MARK: - Schedule

    private var scheduleCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                timeBlock(title: "ARRIVES", value: port.arrivalAt.portClockString(in: zone), tint: .primary, large: false)
                Spacer()
                timeBlock(title: "ALL ABOARD", value: port.allAboardAt.portClockString(in: zone), tint: Theme.sunset, large: true)
            }

            Divider()

            Text("Times are on the port’s clock (\(port.timeZone)). On your phone, all aboard is \(port.allAboardAt.portClockString(in: .current)).")
                .font(.footnote)
                .foregroundStyle(.secondary)

            if port.allAboardAt > Date() {
                Button {
                    LiveActivityManager.start(for: port, tripName: portsViewModel.trip.name)
                    isTrackingOnLockScreen = LiveActivityManager.isTracking(portId: port.id)
                } label: {
                    Label(
                        isTrackingOnLockScreen ? "Counting down on your Lock Screen" : "Count down on my Lock Screen",
                        systemImage: "lock.iphone"
                    )
                    .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderless)
                .disabled(isTrackingOnLockScreen)
            }
        }
        .padding(Theme.Spacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func timeBlock(title: String, value: String, tint: Color, large: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(tint == .primary ? Color.secondary : tint)
            Text(value)
                .font(large ? .title.weight(.bold) : .title2.weight(.semibold))
                .foregroundStyle(tint)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Forecast

    private var forecastCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.small) {
            Text("FORECAST")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

            forecastBody

            Text("For the day you arrive, at the port.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(Theme.Spacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    @ViewBuilder
    private var forecastBody: some View {
        switch viewModel.forecast {
        case .idle, .loading:
            LoadingRow(text: "Loading forecast…")

        case .loaded(let forecast):
            ForecastHighlight(forecast: forecast)

        case .error(let error):
            forecastErrorRow(error)
        }
    }

    // "Too far ahead" and "date has passed" are not failures, so they get no retry button
    @ViewBuilder
    private func forecastErrorRow(_ error: Error) -> some View {
        if PortDetailViewModel.isExpectedGap(error) {
            ErrorRow(message: PortDetailViewModel.message(for: error), systemImage: "clock")
        } else {
            ErrorRow(message: PortDetailViewModel.message(for: error)) {
                Task { await viewModel.loadForecast(for: port) }
            }
        }
    }

    // MARK: - Excursions

    private var excursionsHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            SectionTitle(text: "Excursions")
            if excursionsViewModel.bookedTotal > 0 {
                Text("Booked \(excursionsViewModel.bookedTotal, format: .currency(code: currencyCode))")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var excursionRows: some View {
        switch excursionsViewModel.state {
        case .idle, .loading:
            LoadingRow(text: "Loading excursions…")
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()
                .cardRow()

        case .error(let error):
            ErrorRow(message: UserFacingError.message(for: error)) {
                Task { await excursionsViewModel.load() }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()
            .cardRow()

        case .loaded(let excursions):
            if excursions.isEmpty {
                EmptyRow(
                    systemImage: "figure.hiking",
                    title: "No excursions planned yet",
                    message: access.canEdit ? "Add tours and activities for this port." : nil
                )
                .padding(14)
                .cardStyle()
                .cardRow()
            } else {
                ForEach(excursions) { excursion in
                    excursionRow(excursion)
                }
            }
        }
    }

    private func excursionRow(_ excursion: Excursion) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.medium) {
            Button {
                Task { await excursionsViewModel.toggleBooked(excursion) }
            } label: {
                Image(systemName: excursion.isBooked ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(excursion.isBooked ? Color.green : Color.secondary)
                    .symbolEffect(.bounce, value: excursion.isBooked)
            }
            .buttonStyle(.plain)
            .disabled(!access.canEdit)
            .accessibilityLabel(excursion.isBooked ? "Booked" : "Not booked")
            .accessibilityHint(access.canEdit ? "Double tap to change" : "")
            .sensoryFeedback(.selection, trigger: excursion.isBooked)

            VStack(alignment: .leading, spacing: 3) {
                Text(excursion.title)
                    .font(.headline)
                if let startsAt = excursion.startsAt {
                    Text(startsAt.portTimeString(in: zone))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let cost = excursion.cost {
                    Text(cost, format: .currency(code: currencyCode))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let notes = excursion.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            // Text next to the icon, so status never depends on color alone
            Text(excursion.isBooked ? "Booked" : "Not booked")
                .font(.caption.weight(.semibold))
                .foregroundStyle(excursion.isBooked ? Color.green : Color.secondary)
                .accessibilityHidden(true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .cardRow(top: 5, bottom: 5)
        .swipeActions {
            if access.canEdit {
                Button(role: .destructive) {
                    Task { await excursionsViewModel.delete(excursion) }
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }

    private var addExcursionButton: some View {
        Button {
            showAddExcursion = true
        } label: {
            Label("Add Excursion", systemImage: "plus.circle.fill")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(14)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
        .cardStyle()
    }

    private func notesCard(_ notes: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("NOTES")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(notes)
        }
        .padding(Theme.Spacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }
}

// The loaded forecast, in its own view so the compiler has less to work out at once
private struct ForecastHighlight: View {
    let forecast: DailyForecast

    @ScaledMetric(relativeTo: .largeTitle) private var iconSize: CGFloat = 52
    @ScaledMetric(relativeTo: .largeTitle) private var temperatureSize: CGFloat = 44

    private var high: Int { Int(forecast.highF.rounded()) }

    var body: some View {
        HStack(spacing: Theme.Spacing.medium) {
            Image(systemName: forecast.conditionSymbol)
                .font(.system(size: iconSize))
                .symbolRenderingMode(.multicolor)

            VStack(alignment: .leading, spacing: 2) {
                Text("\(high)°")
                    .font(.system(size: temperatureSize, weight: .bold, design: .rounded))
                Text(forecast.conditionText)
                    .font(.headline)
                Text(forecast.temperatureSummary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Label(forecast.rainSummary, systemImage: "drop.fill")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(forecast.accessibilityDescription)
    }
}
