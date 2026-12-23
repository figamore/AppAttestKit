import Foundation
import XCTest
import AppAttestKit

/// Check the wire format of the companion server without requiring a device.
final class ServerResponseTests: XCTestCase {
    private let decoder = JSONDecoder()

    func testNonceResponse() throws {
        let json = Data(#"{"nonce":"AQIDBA=="}"#.utf8)
        let response = try decoder.decode(NonceResponse.self, from: json)
        XCTAssertEqual(response.nonce, "AQIDBA==")
    }

    func testSuccessfulRegistration() throws {
        let json = Data(#"{"success":true}"#.utf8)
        let response = try decoder.decode(AttestationResponse.self, from: json)
        XCTAssertEqual(response.success, true)
        XCTAssertNil(response.error)
    }

    func testProtectedRouteIncludesCountAndExtraFields() throws {
        let json = Data(#"{"assertionsCount":2,"message":"OK","deviceId":"demo-device"}"#.utf8)
        let response = try decoder.decode(AssertionsCountResponse.self, from: json)
        XCTAssertEqual(response.assertionsCount, 2)
    }

    func testErrorIsNotAProtectedRouteSuccess() throws {
        let json = Data(#"{"error":"Assertion validation failed"}"#.utf8)
        XCTAssertThrowsError(try decoder.decode(AssertionsCountResponse.self, from: json))
        let response = try decoder.decode(ErrorResponse.self, from: json)
        XCTAssertEqual(response.error, "Assertion validation failed")
    }
}
