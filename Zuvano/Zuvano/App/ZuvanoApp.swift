import SwiftData
import SwiftUI

@main
struct ZuvanoApp: App {
    private let modelContainer: ModelContainer?

    init() {
        modelContainer = try? ZuvanoModelContainer.make()
    }

    var body: some Scene {
        WindowGroup {
            if let modelContainer {
                RootView()
                    .modelContainer(modelContainer)
            } else {
                StorageUnavailableView()
            }
        }
    }
}

/// Shown instead of terminating when the local store can't be opened, for example when storage is full.
private struct StorageUnavailableView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "externaldrive.badge.exclamationmark")
                .font(.largeTitle)
                .foregroundStyle(ZuvanoColors.secondaryText)
                .accessibilityHidden(true)
            Text("Zuvano can't open its storage")
                .font(.title2.bold())
                .foregroundStyle(ZuvanoColors.primaryText)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text("Nothing was deleted. Free up some space on your iPhone, then close Zuvano and open it again.")
                .font(.body)
                .foregroundStyle(ZuvanoColors.secondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .zuvanoContentBackground()
    }
}
