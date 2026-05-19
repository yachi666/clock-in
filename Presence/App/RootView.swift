import CoreLocation
import OSLog
import SwiftData
import SwiftUI

/// Root view: reads persisted workplace on launch, routes to Setup or Dashboard,
/// and owns the tracking infrastructure lifetime.
@MainActor
struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage(PresenceAppearanceMode.storageKey) private var appearanceModeRaw = PresenceAppearanceMode.system.rawValue

    @State private var appState = AppState()
    @State private var storeLoadError = false
    @State private var setupLoadGate = RootSetupLoadGate()

    // Held as @State so their lifetimes are tied to this view.
    @State private var trackingSession = TrackingSession()
    @State private var trackedWorkplaceDraft: WorkplaceDraft?

    private let logger = Logger(subsystem: "com.presence.app", category: "Setup")

    var body: some View {
        Group {
            if storeLoadError {
                ContentUnavailableView {
                    Label("Configuration Error", systemImage: "exclamationmark.triangle")
                } description: {
                    Text("Could not load your saved workplace.")
                } actions: {
                    Button("Try Again") {
                        storeLoadError = false
                        Task { await loadPersistedSetup() }
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else if appState.hasCompletedSetup {
                DashboardLoader()
                    .environment(appState)
            } else {
                SetupView(
                    appState: appState,
                    store: AttendanceStore(context: modelContext)
                )
                .environment(appState)
            }
        }
        .preferredColorScheme(PresenceAppearanceMode(rawValue: appearanceModeRaw)?.colorScheme)
        .task {
            guard setupLoadGate.shouldLoadPersistedSetup() else { return }
            await loadPersistedSetup()
        }
        .onChange(of: appState.hasCompletedSetup) { _, completed in
            if RootTrackingStartPolicy.shouldStartTracking(
                setupCompleted: completed,
                hasWorkplaceDraft: appState.workplaceDraft != nil,
                hasExistingMonitor: trackingSession.locationMonitor != nil
            ) {
                startTrackingIfReady(for: appState.workplaceDraft)
            }
        }
        .onChange(of: appState.workplaceDraft) { _, newDraft in
            startTrackingIfReady(for: newDraft)
        }
    }

    private func loadPersistedSetup() async {
        let store = AttendanceStore(context: modelContext)
        do {
#if DEBUG
            try PresenceDemoDataSeeder.seedIfRequested(store: store, context: modelContext)
#endif
            guard let config = try store.fetchWorkplace(), config.completedSetup else { return }
            appState.completeSetup(latitude: config.latitude, longitude: config.longitude, radiusMeters: config.radiusMeters)
            startTrackingIfReady(for: appState.workplaceDraft)
        } catch {
            logger.error("Failed to load persisted workplace config: \(error, privacy: .public)")
            storeLoadError = true
        }
    }

    private func startTrackingIfReady(for draft: WorkplaceDraft?) {
        guard appState.hasCompletedSetup,
              let draft,
              draft != trackedWorkplaceDraft
        else { return }
        trackedWorkplaceDraft = draft
        startTracking(latitude: draft.latitude, longitude: draft.longitude, radiusMeters: draft.radiusMeters)
    }

    private func startTracking(latitude: Double, longitude: Double, radiusMeters: Double) {
        if let existingMonitor = trackingSession.locationMonitor {
            existingMonitor.startMonitoring(
                coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude),
                radius: radiusMeters
            )
            if let coordinator = trackingSession.coordinator {
                processPendingCandidates(with: coordinator)
            }
            return
        }

        let store = AttendanceStore(context: modelContext)
        let activityController = PresenceActivityController()
        let coordinator = TrackingCoordinator(store: store, activityController: activityController)
        let monitor = LocationMonitor()
        let bridge = LocationEventBridge(coordinator: coordinator)
        monitor.delegate = bridge
        monitor.startMonitoring(
            coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude),
            radius: radiusMeters
        )
        trackingSession.coordinator = coordinator
        trackingSession.locationMonitor = monitor
        trackingSession.bridge = bridge
        processPendingCandidates(with: coordinator)
    }

    private func processPendingCandidates(with coordinator: TrackingCoordinator) {
        Task {
            do {
                try await coordinator.processPendingCandidates(validationDate: Date())
            } catch {
                logger.error("Failed to process pending tracking candidates: \(error, privacy: .public)")
            }
        }
    }
}

enum PresenceAppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    static let storageKey = "presenceAppearanceMode"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system:
            return "System"
        case .light:
            return "Light"
        case .dark:
            return "Dark"
        }
    }

    var systemImage: String {
        switch self {
        case .system:
            return "circle.lefthalf.filled"
        case .light:
            return "sun.max.fill"
        case .dark:
            return "moon.fill"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }
}

// MARK: - Tracking session container

/// Holds tracking objects as a reference type so @State can capture them.
/// @MainActor isolation serialises all access, satisfying Sendable.
@MainActor
private final class TrackingSession {
    var locationMonitor: LocationMonitor?
    var coordinator: TrackingCoordinator?
    var bridge: LocationEventBridge?
}

struct RootSetupLoadGate {
    private var didAttemptLoad = false

    mutating func shouldLoadPersistedSetup() -> Bool {
        guard !didAttemptLoad else { return false }
        didAttemptLoad = true
        return true
    }
}

enum RootTrackingStartPolicy {
    static func shouldStartTracking(
        setupCompleted: Bool,
        hasWorkplaceDraft: Bool,
        hasExistingMonitor: Bool
    ) -> Bool {
        setupCompleted && hasWorkplaceDraft
    }
}
