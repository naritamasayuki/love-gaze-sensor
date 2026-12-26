import XCTest
@testable import LoveGazeSensor

final class AnonymousFeedbackServiceTests: XCTestCase {
    func testMakePayloadTrimsWhitespaceAndExcludesPersonalInfo() throws {
        let service = AnonymousFeedbackService(
            appVersionProvider: { "1.2 (10)" },
            osVersionProvider: { "iOS 18.2.0" }
        )

        let payload = try service.makePayload(
            category: .featureRequest,
            rawMessage: "  診断結果のシェア画像をもっと増やしてほしいです！\n "
        )

        XCTAssertEqual(payload.app_name, "恋の視線センサー (Love Gaze Sensor)")
        XCTAssertEqual(payload.app_version, "1.2 (10)")
        XCTAssertEqual(payload.os_version, "iOS 18.2.0")
        XCTAssertEqual(payload.category, "機能要望 (Feature Request)")
        XCTAssertEqual(payload.message, "診断結果のシェア画像をもっと増やしてほしいです！")
        XCTAssertTrue(payload._subject.contains("恋の視線センサー"))

        let encoded = try JSONEncoder().encode(payload)
        let jsonString = try XCTUnwrap(String(data: encoded, encoding: .utf8))
        XCTAssertFalse(jsonString.contains("email"))
        XCTAssertFalse(jsonString.contains("userName"))
    }

    func testMakePayloadThrowsForEmptyOrWhitespaceMessage() {
        let service = AnonymousFeedbackService()

        XCTAssertThrowsError(try service.makePayload(category: .bugReport, rawMessage: "   \n\t  ")) { error in
            XCTAssertEqual(error as? AnonymousFeedbackService.FeedbackError, .emptyMessage)
        }
    }

    func testMakePayloadThrowsWhenMessageExceedsMaxLength() {
        let service = AnonymousFeedbackService()
        let longMessage = String(repeating: "あ", count: AnonymousFeedbackService.maxMessageLength + 1)

        XCTAssertThrowsError(try service.makePayload(category: .other, rawMessage: longMessage)) { error in
            XCTAssertEqual(
                error as? AnonymousFeedbackService.FeedbackError,
                .messageTooLong(maxLength: AnonymousFeedbackService.maxMessageLength)
            )
        }
    }

    func testSubmitSucceedsOn200Response() async throws {
        var capturedRequest: URLRequest?
        let service = AnonymousFeedbackService(
            transport: { request in
                capturedRequest = request
                let response = HTTPURLResponse(
                    url: AnonymousFeedbackService.endpointURL,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )!
                return (Data("{\"success\":\"true\"}".utf8), response)
            },
            appVersionProvider: { "1.2 (10)" },
            osVersionProvider: { "iOS 18.2.0" }
        )

        try await service.submit(category: .bugReport, message: "写真選択時に少し重いです")

        XCTAssertEqual(capturedRequest?.httpMethod, "POST")
        XCTAssertEqual(capturedRequest?.url, AnonymousFeedbackService.endpointURL)
        XCTAssertEqual(capturedRequest?.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(capturedRequest?.value(forHTTPHeaderField: "Accept"), "application/json")
    }

    func testSubmitThrowsServerErrorOn500Response() async {
        let service = AnonymousFeedbackService(
            transport: { _ in
                let response = HTTPURLResponse(
                    url: AnonymousFeedbackService.endpointURL,
                    statusCode: 500,
                    httpVersion: nil,
                    headerFields: nil
                )!
                return (Data("Server Error".utf8), response)
            }
        )

        do {
            try await service.submit(category: .other, message: "テストメッセージ")
            XCTFail("Expected serverError")
        } catch let error as AnonymousFeedbackService.FeedbackError {
            XCTAssertEqual(error, .serverError(statusCode: 500))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testSubmitThrowsNetworkErrorOnTransportFailure() async {
        let service = AnonymousFeedbackService(
            transport: { _ in
                throw URLError(.notConnectedToInternet)
            }
        )

        do {
            try await service.submit(category: .featureRequest, message: "テストメッセージ")
            XCTFail("Expected networkError")
        } catch let error as AnonymousFeedbackService.FeedbackError {
            if case .networkError = error {
                // OK
            } else {
                XCTFail("Expected networkError, got \(error)")
            }
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}
