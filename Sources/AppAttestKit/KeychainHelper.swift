//
//  KeychainHelper.swift
//  AttestKit
//
//  Native iOS keychain implementation
//

import Foundation
import Security

internal class KeychainHelper {
    
    // MARK: - Error Types
    
    enum KeychainError: Error {
        case duplicateEntry
        case unknown(OSStatus)
        case invalidData
        case itemNotFound
        
        var localizedDescription: String {
            switch self {
            case .duplicateEntry:
                return "Duplicate entry in keychain"
            case .unknown(let status):
                return "Unknown keychain error: \(status)"
            case .invalidData:
                return "Invalid data"
            case .itemNotFound:
                return "Item not found in keychain"
            }
        }
    }
    
    // MARK: - Private Properties
    
    private let service: String
    
    // MARK: - Initialization
    
    init(service: String = Bundle.main.bundleIdentifier ?? "AttestKit") {
        self.service = service
    }
    
    // MARK: - Public Methods
    
    /// Store a string value in the keychain
    /// - Parameters:
    ///   - value: The string value to store
    ///   - key: The key to associate with the value
    /// - Returns: True if successful, false otherwise
    @discardableResult
    func set(_ value: String, forKey key: String) -> Bool {
        guard let data = value.data(using: .utf8) else {
            return false
        }
        return set(data, forKey: key)
    }
    
    /// Store data in the keychain
    /// - Parameters:
    ///   - data: The data to store
    ///   - key: The key to associate with the data
    /// - Returns: True if successful, false otherwise
    @discardableResult
    func set(_ data: Data, forKey key: String) -> Bool {
        // Delete any existing item first
        delete(key)
        
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        
        let status = SecItemAdd(query as CFDictionary, nil)
        return status == errSecSuccess
    }
    
    /// Retrieve a string value from the keychain
    /// - Parameter key: The key for the value to retrieve
    /// - Returns: The string value if found, nil otherwise
    func get(_ key: String) -> String? {
        guard let data = getData(key) else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }
    
    /// Retrieve data from the keychain
    /// - Parameter key: The key for the data to retrieve
    /// - Returns: The data if found, nil otherwise
    func getData(_ key: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecReturnData as String: true
        ]
        
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        
        guard status == errSecSuccess else {
            return nil
        }
        
        return result as? Data
    }
    
    /// Delete a value from the keychain
    /// - Parameter key: The key for the value to delete
    /// - Returns: True if successful or item doesn't exist, false otherwise
    @discardableResult
    func delete(_ key: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
    
    /// Check if a key exists in the keychain
    /// - Parameter key: The key to check
    /// - Returns: True if the key exists, false otherwise
    func exists(_ key: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        
        let status = SecItemCopyMatching(query as CFDictionary, nil)
        return status == errSecSuccess
    }
    
    /// Clear all items from the keychain for this service
    /// - Returns: True if successful, false otherwise
    @discardableResult
    func clear() -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service
        ]
        
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}