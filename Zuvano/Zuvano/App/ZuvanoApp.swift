import SwiftData
import SwiftUI

@main
struct ZuvanoApp: App {
    private let modelContainer: ModelContainer
    @AppStorage(ZuvanoAppearance.preferenceKey) private var appearance = ZuvanoAppearance.system

    init() {
        do {
            modelContainer = try ZuvanoModelContainer.make()
        } catch {
            fatalError("Failed to create model container.")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(appearance.colorScheme)
        }
        .modelContainer(modelContainer)
    }
}
