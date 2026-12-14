import SwiftData
import SwiftUI
import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // De delegate moet direct bij het starten gezet zijn, zodat acties uit meldingen
        // ("Afgerond", "Herinner later") ook verwerkt worden als de app gesloten was.
        NotificationService.shared.configure()
        return true
    }
}

@main
struct IedereDagBeterApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store: AppStore?
    @State private var startupError: String?

    init() {
        do {
            let container = try PersistenceSchema.makeContainer()
            DataProtection.apply()
            _store = State(initialValue: AppStore(container: container))
        } catch {
            _startupError = State(initialValue: error.localizedDescription)
        }
    }

    var body: some Scene {
        WindowGroup {
            if let store {
                RootView()
                    .environment(store)
                    .modelContainer(store.container)
            } else {
                StartupErrorView(message: startupError ?? "Onbekende fout")
            }
        }
    }
}

enum DataProtection {
    /// Zorgt dat de lokale database versleuteld op schijf staat zolang de iPhone na een herstart
    /// nog niet is ontgrendeld (nodig zodat meldingsacties op de achtergrond kunnen werken).
    static func apply() {
        let fm = FileManager.default
        guard let dir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        let attributes: [FileAttributeKey: Any] = [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
        try? fm.setAttributes(attributes, ofItemAtPath: dir.path)
        let files = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        for file in files { try? fm.setAttributes(attributes, ofItemAtPath: file.path) }
    }
}

struct StartupErrorView: View {
    let message: String
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle").font(.largeTitle).foregroundStyle(Theme.accent)
            Text("De gegevens konden niet worden geladen").font(.title3.bold()).multilineTextAlignment(.center)
            Text("Probeer de app opnieuw te starten. Blijft dit gebeuren, herstart dan je iPhone.\n\nDetails: \(message)")
                .font(.footnote).foregroundStyle(Theme.secondaryText).multilineTextAlignment(.center)
        }
        .padding(32)
    }
}
