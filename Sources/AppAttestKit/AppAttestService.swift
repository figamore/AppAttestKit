//
//  AppAttestService.swift
//  AppAttest
//
//  A comprehensive iOS App Attest client for secure device attestation and assertion generation
//

import Foundation
import DeviceCheck
import CryptoKit

// MARK: - Public Response Models

public struct NonceResponse: Decodable {
    public let nonce: String
}

public struct AttestationResponse: Decodable {
    public let success: Bool?
    public let error: String?
}

public struct AssertionsCountResponse: Decodable {
    public let assertionsCount: Int
    
    public init(assertionsCount: Int) {
        self.assertionsCount = assertionsCount
    }
}

public struct ErrorResponse: Decodable {
    public let error: String
}

// MARK: - Main Service Class

@MainActor
public class AppAttestService: ObservableObject {
    // MARK: - Shared Instance (Optional Pattern)
    
    /// Shared instance for app-wide usage. Configure once in your App.swift or SceneDelegate.
    public static let shared = AppAttestService()
    
    // MARK: - Configuration
    
    /// Configuration for the AppAttestService
    public struct Configuration {
        public let serverURL: URL
        public let bundleIdentifier: String?
        
        public init(serverURL: URL, bundleIdentifier: String? = nil) {
            self.serverURL = serverURL
            self.bundleIdentifier = bundleIdentifier
        }
        
        public init(serverURL: String, bundleIdentifier: String? = nil) throws {
            guard let url = URL(string: serverURL) else {
                throw AppAttestService.ConfigurationError.invalidServerURL
            }
            self.init(serverURL: url, bundleIdentifier: bundleIdentifier)
        }
    }
    
    // MARK: - Properties
    
    private var configuration: Configuration?
    private var retrievedAppAttestKeyID: String = ""
    private var retrievedKeyIdentifier: String = ""
    private var isAttesting = false
    
    private let keychain = KeychainHelper()
    
    // MARK: - Initialization
    
    /// Initialize with configuration
    public init(configuration: Configuration) {
        self.configuration = configuration
        retrieveAttestation()
    }
    
    /// Initialize with server URL string
    public convenience init(serverURL: String) throws {
        let config = try Configuration(serverURL: serverURL)
        self.init(configuration: config)
    }
    
    /// Private initializer for shared instance
    private init() {
        // Shared instance requires explicit configuration
    }
    
    /// Configure the shared instance
    public static func configure(with configuration: Configuration) {
        shared.configuration = configuration
        shared.retrieveAttestation()
    }
    
    /// Configure the shared instance with URL string
    public static func configure(serverURL: String) throws {
        let config = try Configuration(serverURL: serverURL)
        configure(with: config)
    }
    
    // MARK: - Computed Properties
    
    private var baseUrl: String {
        guard let config = configuration else {
            fatalError("AppAttestService not configured. Call AppAttestService.configure() or use init(configuration:)")
        }
        return config.serverURL.absoluteString
    }
    
    // MARK: - Public Error Types
    
    public enum ConfigurationError: Error {
        case invalidServerURL
        case notConfigured
        
        public var localizedDescription: String {
            switch self {
            case .invalidServerURL:
                return "Invalid server URL provided"
            case .notConfigured:
                return "AppAttestService not configured. Call configure() first."
            }
        }
    }
    
    public enum AttestationError: Error {
        case invalidKeys
        case unsupported
        case networkError
        case invalidResponse
        case attestationInProgress
        case keychainError
        
        public var localizedDescription: String {
            switch self {
            case .invalidKeys:
                return "Invalid attestation keys. Please re-attest."
            case .unsupported:
                return "App Attest is not supported on this device."
            case .networkError:
                return "Network error occurred during attestation."
            case .invalidResponse:
                return "Invalid response from server."
            case .attestationInProgress:
                return "Attestation is already in progress."
            case .keychainError:
                return "Error accessing keychain."
            }
        }
    }
    
    public enum SignedRequestError: Error {
        case signingFailed
        case invalidResponse
        case serverError(statusCode: Int)
        case networkError
        
        public var localizedDescription: String {
            switch self {
            case .signingFailed:
                return "Failed to sign request."
            case .invalidResponse:
                return "Invalid server response."
            case .serverError(let code):
                return "Server error with status code: \(code)"
            case .networkError:
                return "Network connection error."
            }
        }
    }
    
    // MARK: - Private Implementation
    
    private func retrieveAttestation() {
        let keyIdentifier = keychain.get("keyIdentifier") ?? ""
        let keyId = keychain.get("AppAttestKeyID") ?? ""
        
        if !keyIdentifier.isEmpty && !keyId.isEmpty {
            retrievedAppAttestKeyID = keyId
            retrievedKeyIdentifier = keyIdentifier
            print("Attestation keys found in keychain")
        } else {
            print("No attestation keys found. Will attest on first request.")
        }
    }
    
    private func getDeviceId() -> String {
        if let deviceId = keychain.get("deviceId") {
            return deviceId
        } else {
            let newDeviceId = UUID().uuidString
            keychain.set(newDeviceId, forKey: "deviceId")
            return newDeviceId
        }
    }
    
    private func generateAppAttestKey(challengeNonce: String) async {
        if #available(iOS 14.0, *) {
            do {
                let key = try await DCAppAttestService.shared.generateKey()
                keychain.set(key, forKey: "AppAttestKeyID")
                retrievedAppAttestKeyID = key
                await self.attestKeyWithChallenge(challenge: generateAttestChallengeHash(challengeNonce: challengeNonce), keyId: key)
            } catch  {
                print(error)
            }
        }
    }
    
    private func attestKeyWithChallenge(challenge: Data, keyId: String) async {
        if #available(iOS 14.0, *) {
            do {
                let attestation = try await DCAppAttestService.shared.attestKey(keyId, clientDataHash:challenge)
                try await self.sendAttestationRequest(keyId: keyId, attestationObject: attestation.base64EncodedString())
            } catch  {
                print(error)
            }
        }
    }
    
    private func generateAssertion(clientDataHash: Data) async throws -> String {
        if #available(iOS 14.0, *) {
            let key = getAttestKeyID()
            do {
                let assertion = try await DCAppAttestService.shared.generateAssertion(key, clientDataHash:clientDataHash)
                return assertion.base64EncodedString()
            } catch {
                print(error)
                throw AttestationError.invalidKeys
            }
        } else {
            throw AttestationError.unsupported
        }
    }
    
    private func generateClientDataHash(assertionParams: [String: String]) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        
        guard let jsonData = try? encoder.encode(assertionParams) else { return Data() }
        let clientDataHash = Data(SHA256.hash(data: jsonData))
        return clientDataHash
    }
    
    private func generateAttestChallengeHash(challengeNonce: String) -> Data {
        guard let challenge = Data(base64Encoded: challengeNonce) else { return Data() }
        let hash = Data(SHA256.hash(data: challenge))
        return hash
    }
    
    private func getAttestKeyID() -> String {
        if !retrievedAppAttestKeyID.isEmpty {
            return retrievedAppAttestKeyID
        } else {
            let appAttestKeyId = keychain.get("AppAttestKeyID") ?? ""
            retrievedAppAttestKeyID = appAttestKeyId
            return appAttestKeyId
        }
    }
    
    private func getKeyIdentifier() -> String {
        if !retrievedKeyIdentifier.isEmpty {
            return retrievedKeyIdentifier
        } else {
            let keyIdentifier = keychain.get("keyIdentifier") ?? ""
            retrievedKeyIdentifier = keyIdentifier
            return keyIdentifier
        }
    }
    
    private func sendAttestationRequest(keyId: String, attestationObject: String) async throws {
        guard let url = URL(string: "\(baseUrl)/api/registerattestation") else {
            throw AttestationError.networkError
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(getDeviceId(), forHTTPHeaderField: "device-id")
        request.timeoutInterval = 30.0
        
        let params: [String: Any] = [
            "keyId": keyId,
            "attestationObject": attestationObject
        ]
        
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: params, options: [])
        } catch {
            throw AttestationError.invalidResponse
        }
                
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw AttestationError.invalidResponse
            }
            
            guard httpResponse.statusCode == 200 else {
                print("Attestation registration failed with status: \(httpResponse.statusCode)")
                throw AttestationError.invalidResponse
            }
            
            // Registration successful - save the key identifier
            if !keychain.set(keyId, forKey: "keyIdentifier") {
                throw AttestationError.keychainError
            }
            retrievedKeyIdentifier = keyId
            print("Attestation successfully registered")
            
        } catch {
            print("Attestation request failed: \(error)")
            throw AttestationError.networkError
        }
    }
    
    // MARK: - Public API
    
    /// Check if device supports App Attest
    public static func isSupported() -> Bool {
        if #available(iOS 14.0, *) {
            return DCAppAttestService.shared.isSupported
        }
        return false
    }
    
    /// Clear stored attestation keys (useful for testing or re-attestation)
    public func clearAttestation() {
        keychain.delete("AppAttestKeyID")
        keychain.delete("keyIdentifier")
        keychain.delete("deviceId")
        retrievedAppAttestKeyID = ""
        retrievedKeyIdentifier = ""
        print("Attestation keys cleared")
    }
    
    /// Request nonce and perform attestation
    public func getNonceAndRequestAttestation() async throws {
        guard !isAttesting else {
            throw AttestationError.attestationInProgress
        }
        
        isAttesting = true
        defer { isAttesting = false }
        
        guard let url = URL(string: baseUrl + "/api/nonce") else {
            throw AttestationError.networkError
        }
        
        var request = URLRequest(url: url)
        request.setValue(getDeviceId(), forHTTPHeaderField: "device-id")
        request.timeoutInterval = 30.0
        
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse,
                  httpResponse.statusCode == 200 else {
                throw AttestationError.invalidResponse
            }
            
            let decoder = JSONDecoder()
            let result = try decoder.decode(NonceResponse.self, from: data)
            
            await generateAppAttestKey(challengeNonce: result.nonce)
        } catch {
            print("Nonce request failed: \(error)")
            throw AttestationError.networkError
        }
    }
    
    /// Generate a signed assertion request
    public func generateSignedAssertionRequest(request: URLRequest, userId: String) async throws -> URLRequest {
        var outputRequest = request
        let nonce = String(Int(Date().timeIntervalSince1970))
        outputRequest.addValue(nonce, forHTTPHeaderField: "nonce")
        outputRequest.addValue(getDeviceId(), forHTTPHeaderField: "device-id")
        outputRequest.addValue(userId, forHTTPHeaderField: "user-id")
        
        guard let requestHeaders = outputRequest.allHTTPHeaderFields else {
            throw SignedRequestError.signingFailed
        }
        
        var clientData = [String: String]()
        for key in requestHeaders.keys {
            clientData[key.lowercased()] = requestHeaders[key]
        }
        
        let assertionInputs = Array(clientData.keys).sorted() // Sort for consistency
        let clientDataHash = generateClientDataHash(assertionParams: clientData)
        
        // Check if we have valid keys, if not attempt attestation
        if getKeyIdentifier().isEmpty || getAttestKeyID().isEmpty {
            print("No valid keys found, starting attestation process...")
            try await getNonceAndRequestAttestation()
            print("Attestation process completed")
        }
        
        let signature: String
        do {
            signature = try await generateAssertion(clientDataHash: clientDataHash)
        } catch {
            print("First assertion attempt failed, trying re-attestation")
            try await getNonceAndRequestAttestation()
            signature = try await generateAssertion(clientDataHash: clientDataHash)
        }
        
        let keyIdentifier = getKeyIdentifier()
        guard !keyIdentifier.isEmpty else {
            print("ERROR: Key identifier still empty after attestation")
            throw SignedRequestError.signingFailed
        }
        
        outputRequest.setValue(signature, forHTTPHeaderField: "signature")
        outputRequest.setValue(keyIdentifier, forHTTPHeaderField: "key-id")
        outputRequest.setValue(assertionInputs.joined(separator: ";"), forHTTPHeaderField: "assertion-inputs")
        
        return outputRequest
    }

    /// Send a signed request with automatic attestation handling
    public func sendSignedRequest(request: URLRequest, userId: String) async throws -> (Data, URLResponse) {
        let signedRequest = try await generateSignedAssertionRequest(request: request, userId: userId)
        
        do {
            let (data, response) = try await URLSession.shared.data(for: signedRequest)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw SignedRequestError.invalidResponse
            }
            
            switch httpResponse.statusCode {
            case 200:
                return (data, response)
            case 422:
                // Server indicates re-attestation needed
                print("Server requested re-attestation")
                try await getNonceAndRequestAttestation()
                let newSignedRequest = try await generateSignedAssertionRequest(request: request, userId: userId)
                let (retryData, retryResponse) = try await URLSession.shared.data(for: newSignedRequest)
                return (retryData, retryResponse)
            default:
                throw SignedRequestError.serverError(statusCode: httpResponse.statusCode)
            }
        } catch {
            if error is SignedRequestError {
                throw error
            } else {
                throw SignedRequestError.networkError
            }
        }
    }
}