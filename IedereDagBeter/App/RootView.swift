import LocalAuthentication
import SwiftUI

struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var locked = false

    var body: some View {
        Group {
            if let profile = store.profile, profile.onboardingCompleted {
                MainTabView()
            } else {
                OnboardingView()
            }
        }
        .tint(Theme.primary)
        .preferredColorScheme(colorScheme)
        .overlay {
            if locked {
                LockView { locked = false }
                    .transition(.opacity)
            }
        }
        .task {
            if store.profile?.appLockEnabled == true { locked = true }
            await store.refreshForToday()
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                Task { await store.refreshForToday() }
            case .background:
                if store.profile?.appLockEnabled == true { locked = true }
            default:
                break
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            Task { await store.refreshForToday(timeZoneChanged: true) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            Task { await store.refreshForToday() }
        }
        .alert("Let op", isPresented: Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { store.errorMessage = nil }
        } message: {
            Text(store.errorMessage ?? "")
        }
    }

    private var colorScheme: ColorScheme? {
        switch store.profile?.appearance ?? .systeem {
        case .systeem: nil
        case .licht: .light
        case .donker: .dark
        }
    }
}

struct MainTabView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("Vandaag", systemImage: "sun.max") }
            MenuView()
                .tabItem { Label("Mijn Menu", systemImage: "fork.knife") }
            ProgressOverviewView()
                .tabItem { Label("Voortgang", systemImage: "chart.line.uptrend.xyaxis") }
            HabitsView()
                .tabItem { Label("Gewoontes", systemImage: "leaf") }
            MoreView()
                .tabItem { Label("Meer", systemImage: "ellipsis.circle") }
        }
    }
}

enum AppLock {
    static func authenticate() async -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            // Geen toegangscode ingesteld op de iPhone: vergrendeling is dan niet mogelijk.
            return true
        }
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication,
                                                  localizedReason: "Ontgrendel je persoonlijke gezondheidsgegevens")) ?? false
    }

    static var isAvailable: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }
}

struct LockView: View {
    let onUnlock: () -> Void
    @State private var failed = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 20) {
                Image(systemName: "lock.fill").font(.system(size: 44)).foregroundStyle(Theme.primary)
                Text("iedere dag beter").font(.title2.bold())
                Text("Je gegevens zijn vergrendeld.").foregroundStyle(Theme.secondaryText)
                if failed {
                    Text("Ontgrendelen is niet gelukt. Probeer het opnieuw.").font(.footnote).foregroundStyle(Theme.accent)
                }
                Button("Ontgrendel") { unlock() }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.horizontal, 40)
            }
        }
        .task { unlock() }
    }

    private func unlock() {
        Task {
            if await AppLock.authenticate() { onUnlock() } else { failed = true }
        }
    }
}
