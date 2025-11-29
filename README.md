<p align="center">
  <img src="assets/logo.png" alt="AppAttestKit" width="128" style="border-radius: 20px;">
</p>

# AppAttestKit: Swift Package for iOS Device Attestation

A lightweight Swift Package for iOS App Attest integration that provides secure device attestation and assertion generation. Protects your APIs from unauthorized access by ensuring requests come from genuine iOS devices.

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
- Xcode 13.0+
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

1. In Xcode, go to **File → Add Package Dependencies**
2. Enter the repository URL: `https://github.com/figamore/AppAttestKit`
3. Choose the latest version and add to your target

### Swift Package Manager

Add to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/figamore/AppAttestKit", from: "1.0.0")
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
            let (_, _) = try await attestationService.sendSignedRequest(request: request, userId: "user123")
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
        
        let (data, _) = try await attestationService.sendSignedRequest(
            request: request, 
            userId: userId
        )
        
        return data
    }
}
```

## API Reference

### AppAttestService

#### Initialization
```swift
let service = AppAttestService(baseUrl: "https://your-server.com")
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

Complete working examples are available in the `Examples/` directory:
- **iOS-Client**: Simple SwiftUI app showing basic integration
- Perfect for understanding how to integrate AttestKit in your app
- Features automatic attestation, signed requests, and error handling

## Server Integration

**Complete the integration with the companion Node.js server package:**

**[app-attest-server](https://github.com/figamore/app-attest-server)** - Node.js package for server-side validation

### Required Server Endpoints

Your server needs these three endpoints:

1. **GET `/api/nonce`** - Returns challenge nonce for attestation
2. **POST `/api/registerattestation`** - Validates and stores device attestation
3. **POST `/api/protectedroute`** - Your protected endpoints with assertion validation

See the [app-attest-server documentation](https://github.com/figamore/app-attest-server) for complete server setup instructions.

## Important Notes

- **Device Requirement**: App Attest only works on real iOS devices, not simulators
- **iOS Version**: Requires iOS 14.0 or later
- **Automatic Flow**: Attestation happens automatically on first request
- **Re-attestation**: Package handles re-attestation automatically when server returns 422
- **Security**: Store server URLs and user identifiers securely

## Testing

1. Use real iOS devices for testing (simulators don't support App Attest)
2. Set up the companion [app-attest-server](https://github.com/figamore/app-attest-server) server
3. Configure server for development mode during testing

## License

MIT License - see LICENSE file for details.