import Testing
@testable import PostikShared

@Test("Greeting exposes Swift 6.3 message")
func greetingMessage() {
    let message = Greeting().message()
    #expect(message.contains("Postik"))
    #expect(message.contains("Swift 6.3"))
}

@Test("Design tokens expose primary sage green and warm cream palette")
func designTokensPrimaryColor() {
    #expect(PostikColors.primary.hex == "#487453")
    #expect(PostikColors.primary.argb == 0xFF487453)
    #expect(PostikColors.background.hex == "#F4F4EC")
    #expect(PostikMetrics.pinLength == 6)
}

@Test("PhoneNumber formats E.164 and validates basic length")
func phoneNumberFormatting() {
    let phone = PhoneNumber(countryCode: "+1", nationalNumber: "555-123-4567")
    #expect(phone.e164Formatted == "+15551234567")
    #expect(phone.isValidBasic)
}

@Test("InMemoryTokenStorage persists and clears tokens")
func inMemoryTokenStorageLifecycle() async throws {
    let storage = InMemoryTokenStorage()
    try await storage.saveTokens(accessToken: "access-1", refreshToken: "refresh-1")
    #expect(await storage.getAccessToken() == "access-1")
    #expect(await storage.getRefreshToken() == "refresh-1")

    try await storage.clearAllTokens()
    #expect(await storage.getAccessToken() == nil)
    #expect(await storage.getRefreshToken() == nil)
}
