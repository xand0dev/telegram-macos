import XCTest
@testable import LocalAgent

final class AIAgentAccessTests: LocalAgentTestCase {
    func testReadOnlyDeniesWritesAndKeepsReads() {
        let write = LocalAgentPermissions.defaultActions.first { $0.value == .confirm }!.key
        let read = "mini_app_read"
        XCTAssertEqual(LocalAgentPermissions.defaultActions[read], .allow)
        let permissions = LocalAgentPermissions().limited(by: AIAgentAccess(level: .readOnly), allowedChats: nil)
        XCTAssertEqual(permissions.rule(for: write), .deny)
        XCTAssertEqual(permissions.rule(for: read), .allow)
    }

    func testAskConfirmsWritesEvenWithFullAccess() {
        let write = LocalAgentPermissions.defaultActions.first { $0.value == .confirm }!.key
        let permissions = LocalAgentPermissions(fullAccess: true).limited(by: AIAgentAccess(level: .ask), allowedChats: nil)
        XCTAssertEqual(permissions.rule(for: write), .confirm)
    }

    func testFolderScopeBlocksChatsOutsideIt() {
        let permissions = LocalAgentPermissions().limited(by: AIAgentAccess(folders: [2]), allowedChats: ["user-1"])
        XCTAssertFalse(permissions.isBlocked(LocalAgentChat(id: "user-1", title: "A", kind: .user, username: nil, unread: 0)))
        XCTAssertTrue(permissions.isBlocked(LocalAgentChat(id: "user-2", title: "B", kind: .user, username: nil, unread: 0)))
    }

    func testAgentAccessPreservesBaseScopeAndWriteCap() {
        let base = LocalAgentPermissions(blockedChats: ["2"]).limited(by: AIAgentAccess(level: .ask), allowedChats: ["1", "2"])
        let result = base.limited(by: AIAgentAccess(), allowedChats: ["2", "3"])
        XCTAssertEqual(result.allowedChats, ["2"])
        XCTAssertEqual(result.writeCap, .confirm)
        XCTAssertTrue(result.isBlocked(LocalAgentChat(id: "2", title: "Blocked", kind: .user, username: nil, unread: 0)))
        let readOnly = result.limited(by: AIAgentAccess(level: .readOnly), allowedChats: nil)
        XCTAssertEqual(readOnly.writeCap, .deny)
        XCTAssertEqual(readOnly.limited(by: AIAgentAccess(level: .ask), allowedChats: nil).writeCap, .deny)
    }

    func testStoreDropsDefaultEntries() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = AIAgentAccessStore(url: url)
        store.set(AIAgentAccess(level: .readOnly, folders: [3]), for: "agent-7")
        XCTAssertEqual(AIAgentAccessStore(url: url).access(for: "agent-7"), AIAgentAccess(level: .readOnly, folders: [3]))
        store.set(AIAgentAccess(), for: "agent-7")
        XCTAssertEqual(AIAgentAccessStore(url: url).access(for: "agent-7"), AIAgentAccess())
    }
}
