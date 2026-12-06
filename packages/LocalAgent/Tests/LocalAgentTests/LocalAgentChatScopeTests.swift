import XCTest
@testable import LocalAgent

final class LocalAgentChatScopeTests: XCTestCase {
    private let scope = LocalAgentChatScope(account: 8, mode: .selected, peers: [11], folders: [4: [22, 33], 5: [33]])

    func testFolderRequiresApprovedAndCurrentExplicitMembership() {
        let chats = scope.allowedChats(for: 8) { folder in folder == 4 ? [22, 44] : [33] }
        XCTAssertEqual(chats, ["11", "22", "33"])
        XCTAssertEqual(scope.allowedChats(for: 8) { _ in nil }, ["11"])
        XCTAssertEqual(scope.allowedChats(for: 8) { _ in [44] }, ["11"])
    }

    func testAccountChangeDeniesBeforeReadingAnyFolder() {
        for account in [nil, Int64(9)] {
            XCTAssertEqual(scope.allowedChats(for: account) { _ in XCTFail(); return [] }, [])
        }
    }

    func testEmptySelectionAndNoAccess() {
        let empty = LocalAgentChatScope(account: 8, mode: .selected, peers: [], folders: [:])
        let none = LocalAgentChatScope(account: 8, mode: .none, peers: [11], folders: [4: [22]])
        for value in [empty, none] {
            XCTAssertEqual(value.allowedChats(for: 8) { _ in XCTFail(); return [] }, [])
        }
    }

    func testAllChatsRequiresMatchingAccount() {
        let all = LocalAgentChatScope(account: 8, mode: .all, peers: [], folders: [:])
        XCTAssertNil(all.allowedChats(for: 8) { _ in XCTFail(); return [] })
        XCTAssertEqual(all.allowedChats(for: 9) { _ in XCTFail(); return [] }, [])
    }

    func testStoredPolicyRoundTripAndMalformedRecords() throws {
        let stored = try JSONEncoder().encode(scope)
        XCTAssertEqual(try JSONDecoder().decode(LocalAgentChatScope.self, from: stored), scope)
        for field in ["account", "mode", "peers", "folders"] {
            var fields = try XCTUnwrap(JSONSerialization.jsonObject(with: stored) as? [String: Any])
            fields.removeValue(forKey: field)
            XCTAssertThrowsError(try JSONDecoder().decode(LocalAgentChatScope.self, from: JSONSerialization.data(withJSONObject: fields)))
        }
    }

    func testSelectionComposesWithBlockedChatsAndConfirmation() {
        var base = LocalAgentPermissions(blockedChats: ["22"])
        base.actions["send_message"] = .confirm
        let policy = scope.applying(to: base, for: 8) { _ in [22, 33] }
        let chats = [11, 22, 33, 44].map { LocalAgentChat(id: String($0), title: "Fixture", kind: .user, username: nil, unread: 0) }
        XCTAssertEqual(chats.filter { !policy.isBlocked($0) }.map(\.id), ["11", "33"])
        XCTAssertEqual(policy.rule(for: "send_message"), .confirm)
        XCTAssertEqual(base.meet(policy).allowedChats, policy.allowedChats)
        XCTAssertEqual(policy.meet(base).allowedChats, policy.allowedChats)
    }

    func testIntersectingBindingsCanOnlyNarrow() {
        let peer: Set<String> = ["11"]
        XCTAssertEqual(LocalAgentChatScope.intersection(peer, ["11", "22"]), peer)
        XCTAssertEqual(LocalAgentChatScope.intersection(peer, nil), peer)
        XCTAssertEqual(LocalAgentChatScope.intersection(nil, peer), peer)
        XCTAssertNil(LocalAgentChatScope.intersection(nil, nil))
        XCTAssertEqual(LocalAgentChatScope.intersection([], nil), [])
        XCTAssertEqual(LocalAgentChatScope.intersection(peer, ["22"]), [])
    }
}
