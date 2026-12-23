import Foundation
import SQLite3

/// Reads Copilot chat names. A title file is only read again when its modification date changes.
public actor CopilotChatTitleReader {
    private struct Cached {
        var modified: Date
        var title: String?
    }

    private var cache: [String: Cached] = [:]

    public init() {}

    public func title(for chat: CopilotChat) -> String? {
        let key = "\(chat.titleFile)#\(chat.sessionId)"
        let modified = Self.modificationDate(chat.titleFile)
        guard let modified else { return nil }
        if let cached = cache[key], cached.modified == modified { return cached.title }

        let title: String?
        switch chat.kind {
        case .cli:
            title = (try? String(contentsOfFile: chat.titleFile, encoding: .utf8))
                .flatMap(CopilotChat.title(fromWorkspaceYAML:))
        case .local:
            title = Self.readIndex(databasePath: chat.titleFile)
                .flatMap { CopilotChat.title(fromIndexJSON: $0, sessionId: chat.sessionId) }
        }
        cache[key] = Cached(modified: modified, title: title)
        return title
    }

    /// Latest change of the file, including SQLite's write-ahead log when there is one.
    private static func modificationDate(_ path: String) -> Date? {
        let fm = FileManager.default
        guard let main = (try? fm.attributesOfItem(atPath: path))?[.modificationDate] as? Date else { return nil }
        let wal = (try? fm.attributesOfItem(atPath: path + "-wal"))?[.modificationDate] as? Date
        return max(main, wal ?? main)
    }

    /// The chat session index from VS Code's workspace state database, opened read-only.
    static func readIndex(databasePath: String) -> Data? {
        var db: OpaquePointer?
        guard sqlite3_open_v2(databasePath, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            sqlite3_close(db)
            return nil
        }
        defer { sqlite3_close(db) }
        sqlite3_busy_timeout(db, 200)

        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, "SELECT value FROM ItemTable WHERE key = ?1", -1, &statement, nil) == SQLITE_OK else {
            return nil
        }
        defer { sqlite3_finalize(statement) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        sqlite3_bind_text(statement, 1, CopilotChat.indexKey, -1, transient)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }

        let count = Int(sqlite3_column_bytes(statement, 0))
        switch sqlite3_column_type(statement, 0) {
        case SQLITE_BLOB:
            guard let bytes = sqlite3_column_blob(statement, 0) else { return nil }
            return Data(bytes: bytes, count: count)
        default:
            guard let text = sqlite3_column_text(statement, 0) else { return nil }
            return Data(bytes: text, count: count)
        }
    }
}
