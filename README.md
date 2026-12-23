<p align="center">
  <img src="assets/logo.png" alt="AppAttestKit" width="128" style="border-radius: 20px;">
</p>

# AppAttestKit: Swift Package for iOS Device Attestation

AppAttestKit helps your iOS app register an Apple App Attest key and send signed requests. Your backend verifies the proof with the companion Node.js package. Keep user authentication and authorization in place.

**Works seamlessly with [app-attest-server](https://github.com/figamore/app-attest-server), the companion Node.js server package.**

## Table of Contents

- [Requirements](#requirements)
- [Features](#features)
- [Installation](#installation)
  - [Xcode Package Manager](#xcode-package-manager)
  - [Swift Package Manager](#swift-package-manager)
- [Usage](#usage)
  - [Quick Start](#quick-start)
  - [Integration Pattern](#integration-pattern)
- [API Reference](#api-reference)
  - [AppAttestService](#appattestservice)
  - [Error Types](#error-types)
- [Examples](#examples)
- [Server Integration](#server-integration)
  - [Required Server Endpoints](#required-server-endpoints)
- [Important Notes](#important-notes)
- [Testing](#testing)
- [License](#license)

## Requirements

- iOS 14.0+ (App Attest framework)
- Xcode 14+ for the package, Xcode 15+ and iOS 16+ for the demo
- Swift 5.7+
- Real iOS devices (App Attest doesn't work in simulators)

## Features

- **Automatic Attestation**: Handles device attestation seamlessly
- **Assertion Generation**: Creates signed assertions for protected requests  
- **Keychain Storage**: Secure storage of attestation keys
- **Error Handling**: Comprehensive error types with clear messages
- **Device Detection**: Automatic App Attest capability checking
- **Retry Logic**: Automatic re-attestation when needed

## Installation

### Xcode Package Manager

If you cloned this repository, choose **File → Add Package Dependencies → Add Local**. Select the directory containing Package.swift and link AppAttestKit to your app target. Enable App Attest under Signing & Capabilities.

To use a remote package instead, follow these steps.

1. In Xcode, go to **File → Add Package Dependencies**
2. Enter the repository URL: `https://github.com/figamore/AppAttestKit`
3. Choose a release that includes the test sources, or select the main branch to use the latest committed changes. Add AppAttestKit to your target.

### Swift Package Manager

For a sibling checkout, add the local dependency to your `Package.swift` and the AppAttestKit product to your target:

```swift
dependencies: [
    .package(path: "../AppAttestKit")
]
```

## Usage

### Quick Start

**1. Configure once in your App.swift:**

```swift
import SwiftUI
import AppAttestKit

@main
struct YourApp: App {
    init() {
        // Configure AppAttestService once for the entire app
        do {
            try AppAttestService.configure(serverURL: "https://your-server.com")
        } catch {
            print("Failed to configure AppAttestService: \(error)")
        }
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
```

**2. Use in any view throughout your app:**

```swift
import SwiftUI
import AppAttestKit

struct ContentView: View {
    @StateObject private var attestationService = AppAttestService.shared
    @State private var status = "Ready"
    
    var body: some View {
        VStack(spacing: 20) {
            Text("AppAttestKit Example")
                .font(.largeTitle)
            
            Text(status)
            
            Button("Send Signed Request") {
                Task { await sendSecureRequest() }
            }
            .disabled(!AppAttestService.isSupported())
        }
        .padding()
    }
    
    func sendSecureRequest() async {
        guard AppAttestService.isSupported() else {
            status = "App Attest not supported"
            return
        }
        
        status = "Sending request..."
        
        guard let url = URL(string: "https://your-server.com/api/protectedroute") else {
            status = "Invalid URL"
            return
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        
        do {
            let (_, response) = try await attestationService.sendSignedRequest(request: request, userId: "user123")
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            status = "Request successful!"
        } catch {
            status = "Request failed: \(error.localizedDescription)"
        }
    }
}
```

### Integration Pattern

```swift
import AppAttestKit

@MainActor
class APIClient {
    private let attestationService = AppAttestService.shared
        
    func makeSecureRequest(to endpoint: String, userId: String) async throws -> Data {
        guard AppAttestService.isSupported() else {
            throw AppAttestService.AttestationError.unsupported
        }
        
        guard let url = URL(string: endpoint) else {
            throw AppAttestService.SignedRequestError.networkError
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        
        let (data, response) = try await attestationService.sendSignedRequest(
            request: request, 
            userId: userId
        )
        
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return data
    }
}
```

## API Reference

### AppAttestService

#### Initialization
```swift
let service = try AppAttestService(serverURL: "https://your-server.com")
```

#### Public Methods

##### `static func isSupported() -> Bool`
Check if the device supports App Attest.

##### `func sendSignedRequest(request: URLRequest, userId: String) async throws -> (Data, URLResponse)`
Sends a signed request with automatic attestation handling. This is the main method you'll use.

##### `func clearAttestation()`
Clears stored attestation keys. Useful for testing or handling edge cases.

### Error Types

#### AttestationError
- `invalidKeys`: Invalid attestation keys
- `unsupported`: Device doesn't support App Attest
- `networkError`: Network connection issues
- `invalidResponse`: Invalid server response
- `attestationInProgress`: Attestation already in progress
- `keychainError`: Keychain access error

#### SignedRequestError
- `signingFailed`: Failed to sign the request
- `invalidResponse`: Invalid server response
- `serverError(statusCode: Int)`: Server returned error
- `networkError`: Network connection issues

## Examples

<p align="center">
  <img src="assets/demo-app-screenshot.png" alt="Demo App Screenshot" width="300">
</p>

### Run the iPhone demo

Use a supported iPhone and a Mac on a private Wi-Fi network. You need a registered app identifier, its bundle ID, and your Apple Developer Team ID.

1. Start the [companion Node server](https://github.com/figamore/app-attest-server) on the Mac. In Terminal, replace the two sample IDs with yours.

```sh
git clone https://github.com/figamore/app-attest-server
cd app-attest-server/examples/server
npm install
export APPLE_TEAM_ID=ABCDE12345
export BUNDLE_IDENTIFIER=com.example.attestdemo
export NODE_ENV=development
npm start
```

2. Keep the server running. Open [AppAttestDemo.xcodeproj](Examples/iOS-Client/AppAttestDemo.xcodeproj) in Xcode. It links this local package and includes the development App Attest entitlement.
3. Select the AppAttestDemo target, then **Signing & Capabilities**. Choose your team and match the bundle identifier to the server.
4. In Safari on the phone, visit the Mac’s Wi-Fi address on port 3001. Confirm that the server reports your bundle ID. Set `serverURL` in [App.swift](Examples/iOS-Client/App.swift) to that address without the trailing slash. On the phone, localhost points to the phone itself.
5. Run on your iPhone. Tap **Test Protected Route** and allow local network access. After the first success, tap again and check that **Assertion Count** increases. **Fetch User Data** exercises another signed request with a mock profile.

The project includes local networking settings for development with dummy data. Use HTTPS for your deployed backend. The minimalistic example is an alternative view, excluded from the project.

## Server Integration

**Complete the integration with the companion Node.js server package:**

**[app-attest-server](https://github.com/figamore/app-attest-server)** - Node.js package for server-side validation

### Required Server Endpoints

The library calls two fixed registration paths on the configured server.

- **GET `/api/nonce`** returns a registration challenge.
- **POST `/api/registerattestation`** verifies Apple’s evidence and stores the public key.

Pass your own authenticated request to `sendSignedRequest`. The demo uses **POST `/api/protectedroute`** and **POST `/api/user-data`** as examples. Validate the assertion on each protected route. The demo also exposes **GET `/`** for checking the server configuration.

The kit adds the user-id header. Pass the identifier once through the userId argument. Never rely on that value for authentication. The signature covers selected headers and does not automatically bind the HTTP method, path or body. Keep authorization checks on your server.

See the [app-attest-server documentation](https://github.com/figamore/app-attest-server) for complete server setup instructions.

## Important Notes

- **Device Requirement**: App Attest only works on real iOS devices, not simulators
- **iOS Version**: Requires iOS 14.0 or later
- **Automatic Flow**: Attestation happens automatically on first request
- **Re-attestation**: Package handles re-attestation automatically when server returns 422
- **Security**: Store server URLs and user identifiers securely

## Testing

Run `swift test` on a Mac to check the response models. For end-to-end testing, follow these steps.

1. Use real iOS devices for testing (simulators don't support App Attest)
2. Set up the companion [app-attest-server](https://github.com/figamore/app-attest-server) server
3. Configure server for development mode during testing

## License

MIT License - see LICENSE file for details.