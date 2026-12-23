import SwiftUI
import AppAttestKit

@main
struct AppAttestKitDemoApp: App {
    
    // Set this once to the example server’s Wi-Fi address, without a trailing slash.
    static let serverURL = "http://server-url:3001"

    init() {
        configureAppAttestService()
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView(baseUrl: Self.serverURL)
        }
    }
    
    private func configureAppAttestService() {
        do {
            // Configure once for the entire app
            try AppAttestService.configure(serverURL: Self.serverURL)
            print("✅ AppAttestService configured successfully")
        } catch {
            print("❌ Failed to configure AppAttestService: \(error)")
        }
    }
}