import SwiftUI

@main
struct OpenNotebookApp: App {
    @State private var store = NotebookStore()

    var body: some Scene {
        WindowGroup {
            RootWorkspaceView(store: store)
        }
    }
}
