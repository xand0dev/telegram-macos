import Foundation

struct LocalAgentChatScope: Codable, Equatable {
    enum Mode: String, Codable {
        case all
        case selected
        case none
    }

    let account: Int64
    let mode: Mode
    let peers: Set<Int64>
    let folders: [Int32: Set<Int64>]

    func allowedChats(for owner: Int64?, explicitMembers: (Int32) -> Set<Int64>?) -> Set<String>? {
        guard owner == account else {
            return []
        }
        switch mode {
        case .all:
            return nil
        case .none:
            return []
        case .selected:
            var allowed = peers
            for (folder, approved) in folders {
                if let current = explicitMembers(folder) {
                    allowed.formUnion(approved.intersection(current))
                }
            }
            return Set(allowed.map { String($0) })
        }
    }

    func applying(to base: LocalAgentPermissions, for owner: Int64?, explicitMembers: (Int32) -> Set<Int64>?) -> LocalAgentPermissions {
        var result = base
        result.restrict(allowedChats: allowedChats(for: owner, explicitMembers: explicitMembers), writeCap: nil)
        return result
    }

    static func intersection(_ lhs: Set<String>?, _ rhs: Set<String>?) -> Set<String>? {
        switch (lhs, rhs) {
        case let (left?, right?):
            return left.intersection(right)
        case let (left, nil):
            return left
        case let (nil, right):
            return right
        }
    }
}
