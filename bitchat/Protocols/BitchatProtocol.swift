//
// BitchatProtocol.swift
// bitchat
//
// This is free and unencumbered software released into the public domain.
// For more information, see <https://unlicense.org>
//

import Foundation
import CryptoKit

// Privacy-preserving padding utilities
struct MessagePadding {
    // Standard block sizes for padding
    static let blockSizes = [256, 512, 1024, 2048]
    
    // Add PKCS#7-style padding to reach target size
    static func pad(_ data: Data, toSize targetSize: Int) -> Data {
        guard data.count < targetSize else { return data }
        
        let paddingNeeded = targetSize - data.count
        
        // PKCS#7 only supports padding up to 255 bytes
        // If we need more padding than that, don't pad - return original data
        guard paddingNeeded <= 255 else { return data }
        
        var padded = data
        
        // Standard PKCS#7 padding
        var randomBytes = [UInt8](repeating: 0, count: paddingNeeded - 1)
        _ = SecRandomCopyBytes(kSecRandomDefault, paddingNeeded - 1, &randomBytes)
        padded.append(contentsOf: randomBytes)
        padded.append(UInt8(paddingNeeded))
        
        return padded
    }
    
    // Remove padding from data
    static func unpad(_ data: Data) -> Data {
        guard !data.isEmpty else { return data }
        
        // Last byte tells us how much padding to remove
        let paddingLength = Int(data[data.count - 1])
        guard paddingLength > 0 && paddingLength <= data.count else { return data }
        
        return data.prefix(data.count - paddingLength)
    }
    
    // Find optimal block size for data
    static func optimalBlockSize(for dataSize: Int) -> Int {
        // Account for encryption overhead (~16 bytes for AES-GCM tag)
        let totalSize = dataSize + 16
        
        // Find smallest block that fits
        for blockSize in blockSizes {
            if totalSize <= blockSize {
                return blockSize
            }
        }
        
        // For very large messages, just use the original size
        // (will be fragmented anyway)
        return dataSize
    }
}

enum MessageType: UInt8 {
    case announce = 0x01
    case keyExchange = 0x02
    case leave = 0x03
    case message = 0x04  // All user messages (private and broadcast)
    case fragmentStart = 0x05
    case fragmentContinue = 0x06
    case fragmentEnd = 0x07
    case channelAnnounce = 0x08  // Announce password-protected channel status
    case channelRetention = 0x09  // Announce channel retention status
    case deliveryAck = 0x0A  // Acknowledge message received
    case deliveryStatusRequest = 0x0B  // Request delivery status update
    case readReceipt = 0x0C  // Message has been read/viewed
    
    // File Transfer Protocol (0x10-0x1F)
    case fileTransferStart = 0x10    // File transfer initiation with metadata
    case fileTransferData = 0x11     // File data chunks
    case fileTransferAck = 0x12      // Acknowledgment for chunks
    case fileTransferResume = 0x13   // Resume request with missing chunks
    case fileTransferComplete = 0x14 // Transfer completion
    case fileTransferCancel = 0x15   // Cancel transfer
    case fileTransferProgress = 0x16 // Progress update
    case fileTransferError = 0x17    // Error during transfer
    
    // Photo Transfer Protocol (0x18-0x1F)
    case photoTransferStart = 0x18    // Photo transfer start
    case photoTransferData = 0x19     // Photo data chunks
    case photoTransferAck = 0x1A      // Photo chunk acknowledgment
    case photoTransferResume = 0x1B   // Photo transfer resume request
    case photoTransferComplete = 0x1C // Photo transfer complete
    case photoTransferCancel = 0x1D   // Photo transfer cancel
    case photoTransferProgress = 0x1E // Photo transfer progress
    case photoTransferError = 0x1F    // Photo transfer error
    case photoTransferRetry = 0x20    // Photo transfer retry request
}

// Special recipient ID for broadcast messages
struct SpecialRecipients {
    static let broadcast = Data(repeating: 0xFF, count: 8)  // All 0xFF = broadcast
}

struct BitchatPacket: Codable {
    let version: UInt8
    let type: UInt8
    let senderID: Data
    let recipientID: Data?
    let timestamp: UInt64
    let payload: Data
    let signature: Data?
    var ttl: UInt8
    
    init(type: UInt8, senderID: Data, recipientID: Data?, timestamp: UInt64, payload: Data, signature: Data?, ttl: UInt8) {
        self.version = 1
        self.type = type
        self.senderID = senderID
        self.recipientID = recipientID
        self.timestamp = timestamp
        self.payload = payload
        self.signature = signature
        self.ttl = ttl
    }
    
    // Convenience initializer for new binary format
    init(type: UInt8, ttl: UInt8, senderID: String, payload: Data) {
        self.version = 1
        self.type = type
        self.senderID = senderID.data(using: .utf8)!
        self.recipientID = nil
        self.timestamp = UInt64(Date().timeIntervalSince1970 * 1000) // milliseconds
        self.payload = payload
        self.signature = nil
        self.ttl = ttl
    }
    
    var data: Data? {
        BinaryProtocol.encode(self)
    }
    
    func toBinaryData() -> Data? {
        BinaryProtocol.encode(self)
    }
    
    static func from(_ data: Data) -> BitchatPacket? {
        BinaryProtocol.decode(data)
    }
}

// Delivery acknowledgment structure
struct DeliveryAck: Codable {
    let originalMessageID: String
    let ackID: String
    let recipientID: String  // Who received it
    let recipientNickname: String
    let timestamp: Date
    let hopCount: UInt8  // How many hops to reach recipient
    
    init(originalMessageID: String, recipientID: String, recipientNickname: String, hopCount: UInt8) {
        self.originalMessageID = originalMessageID
        self.ackID = UUID().uuidString
        self.recipientID = recipientID
        self.recipientNickname = recipientNickname
        self.timestamp = Date()
        self.hopCount = hopCount
    }
    
    func encode() -> Data? {
        try? JSONEncoder().encode(self)
    }
    
    static func decode(from data: Data) -> DeliveryAck? {
        try? JSONDecoder().decode(DeliveryAck.self, from: data)
    }
}

// Read receipt structure
struct ReadReceipt: Codable {
    let originalMessageID: String
    let receiptID: String
    let readerID: String  // Who read it
    let readerNickname: String
    let timestamp: Date
    
    init(originalMessageID: String, readerID: String, readerNickname: String) {
        self.originalMessageID = originalMessageID
        self.receiptID = UUID().uuidString
        self.readerID = readerID
        self.readerNickname = readerNickname
        self.timestamp = Date()
    }
    
    func encode() -> Data? {
        try? JSONEncoder().encode(self)
    }
    
    static func decode(from data: Data) -> ReadReceipt? {
        try? JSONDecoder().decode(ReadReceipt.self, from: data)
    }
}

// Delivery status for messages
enum DeliveryStatus: Codable, Equatable {
    case sending
    case sent  // Left our device
    case delivered(to: String, at: Date)  // Confirmed by recipient
    case read(by: String, at: Date)  // Seen by recipient
    case failed(reason: String)
    case partiallyDelivered(reached: Int, total: Int)  // For rooms
    
    var displayText: String {
        switch self {
        case .sending:
            return "Sending..."
        case .sent:
            return "Sent"
        case .delivered(let nickname, _):
            return "Delivered to \(nickname)"
        case .read(let nickname, _):
            return "Read by \(nickname)"
        case .failed(let reason):
            return "Failed: \(reason)"
        case .partiallyDelivered(let reached, let total):
            return "Delivered to \(reached)/\(total)"
        }
    }
}

struct BitchatMessage: Codable, Equatable {
    let id: String
    let sender: String
    let content: String
    let timestamp: Date
    let isRelay: Bool
    let originalSender: String?
    let isPrivate: Bool
    let recipientNickname: String?
    let senderPeerID: String?
    let mentions: [String]?  // Array of mentioned nicknames
    let channel: String?  // Channel hashtag (e.g., "#general")
    let encryptedContent: Data?  // For password-protected rooms
    let isEncrypted: Bool  // Flag to indicate if content is encrypted
    var deliveryStatus: DeliveryStatus? // Delivery tracking
    
    // File transfer support
    let fileData: Data?           // File data (for received files)
    let fileMetadata: FileMetadata? // File metadata
    
    // Photo support
    let photoURL: String?         // Path to saved photo file
    
    init(id: String? = nil, sender: String, content: String, timestamp: Date, isRelay: Bool, originalSender: String? = nil, isPrivate: Bool = false, recipientNickname: String? = nil, senderPeerID: String? = nil, mentions: [String]? = nil, channel: String? = nil, encryptedContent: Data? = nil, isEncrypted: Bool = false, deliveryStatus: DeliveryStatus? = nil, fileData: Data? = nil, fileMetadata: FileMetadata? = nil, photoURL: String? = nil) {
        self.id = id ?? UUID().uuidString
        self.sender = sender
        self.content = content
        self.timestamp = timestamp
        self.isRelay = isRelay
        self.originalSender = originalSender
        self.isPrivate = isPrivate
        self.recipientNickname = recipientNickname
        self.senderPeerID = senderPeerID
        self.mentions = mentions
        self.channel = channel
        self.encryptedContent = encryptedContent
        self.isEncrypted = isEncrypted
        self.deliveryStatus = deliveryStatus ?? (isPrivate ? .sending : nil)
        self.fileData = fileData
        self.fileMetadata = fileMetadata
        self.photoURL = photoURL
    }
    
    // Computed property to check if this is a photo message
    var isPhotoMessage: Bool {
        return photoURL != nil
    }
}

// File Transfer Protocol Structures

struct FileMetadata: Codable, Equatable {
    let fileID: String           // Unique file identifier (UUID)
    let fileName: String         // Original filename
    let fileSize: UInt64        // Total file size in bytes
    let chunkSize: UInt32       // Size of each chunk in bytes
    let totalChunks: UInt32     // Total number of chunks
    let checksum: Data          // SHA256 file checksum for integrity
    let fileType: String        // MIME type or file extension
    let timestamp: Date         // When transfer started
    let senderID: String        // Who's sending the file
    let recipientID: String?    // Who's receiving (nil for broadcast)
    let isResumable: Bool       // Whether transfer can be resumed
    
    init(fileID: String, fileName: String, fileSize: UInt64, chunkSize: UInt32, totalChunks: UInt32, checksum: Data, fileType: String, senderID: String, recipientID: String? = nil, isResumable: Bool = true) {
        self.fileID = fileID
        self.fileName = fileName
        self.fileSize = fileSize
        self.chunkSize = chunkSize
        self.totalChunks = totalChunks
        self.checksum = checksum
        self.fileType = fileType
        self.timestamp = Date()
        self.senderID = senderID
        self.recipientID = recipientID
        self.isResumable = isResumable
    }
}

struct FileTransferSession: Codable, Equatable {
    let metadata: FileMetadata
    var receivedChunks: Set<UInt32>  // Which chunks we have received
    var lastActivity: Date           // For timeout handling
    var status: TransferStatus       // Current transfer status
    var progress: Double             // 0.0 to 1.0
    var errorMessage: String?        // Error message if failed
    
    init(metadata: FileMetadata) {
        self.metadata = metadata
        self.receivedChunks = []
        self.lastActivity = Date()
        self.status = .waiting
        self.progress = 0.0
        self.errorMessage = nil
    }
    
    var isComplete: Bool {
        return receivedChunks.count == metadata.totalChunks
    }
    
    var progressPercentage: Double {
        return Double(receivedChunks.count) / Double(metadata.totalChunks)
    }
}

enum TransferStatus: String, Codable, CaseIterable {
    case waiting = "waiting"           // Waiting to start
    case inProgress = "in_progress"    // Transfer in progress
    case paused = "paused"             // Transfer paused
    case completed = "completed"       // Transfer completed successfully
    case failed = "failed"             // Transfer failed
    case cancelled = "cancelled"       // Transfer cancelled by user
    case timeout = "timeout"           // Transfer timed out
    
    var displayText: String {
        switch self {
        case .waiting: return "Waiting..."
        case .inProgress: return "Transferring..."
        case .paused: return "Paused"
        case .completed: return "Completed"
        case .failed: return "Failed"
        case .cancelled: return "Cancelled"
        case .timeout: return "Timed out"
        }
    }
}

struct FileChunk: Codable, Equatable {
    let fileID: String
    let chunkIndex: UInt32
    let data: Data
    let isLastChunk: Bool
    
    init(fileID: String, chunkIndex: UInt32, data: Data, isLastChunk: Bool = false) {
        self.fileID = fileID
        self.chunkIndex = chunkIndex
        self.data = data
        self.isLastChunk = isLastChunk
    }
}

struct FileTransferAck: Codable, Equatable {
    let fileID: String
    let chunkIndex: UInt32
    let success: Bool
    let errorMessage: String?
    
    init(fileID: String, chunkIndex: UInt32, success: Bool, errorMessage: String? = nil) {
        self.fileID = fileID
        self.chunkIndex = chunkIndex
        self.success = success
        self.errorMessage = errorMessage
    }
}

struct FileTransferResume: Codable, Equatable {
    let fileID: String
    let missingChunks: [UInt32]  // Chunks that need to be resent
    let lastReceivedChunk: UInt32? // Last successfully received chunk
    
    init(fileID: String, missingChunks: [UInt32], lastReceivedChunk: UInt32? = nil) {
        self.fileID = fileID
        self.missingChunks = missingChunks
        self.lastReceivedChunk = lastReceivedChunk
    }
}

struct FileTransferProgress: Codable, Equatable {
    let fileID: String
    let progress: Double  // 0.0 to 1.0
    let bytesTransferred: UInt64
    let totalBytes: UInt64
    let chunksReceived: UInt32
    let totalChunks: UInt32
    
    init(fileID: String, progress: Double, bytesTransferred: UInt64, totalBytes: UInt64, chunksReceived: UInt32, totalChunks: UInt32) {
        self.fileID = fileID
        self.progress = progress
        self.bytesTransferred = bytesTransferred
        self.totalBytes = totalBytes
        self.chunksReceived = chunksReceived
        self.totalChunks = totalChunks
    }
}

// MARK: - Photo Transfer Structures

struct PhotoMetadata: Codable, Equatable {
    let fileID: String
    let fileName: String
    let fileSize: UInt64
    let checksum: Data
    let senderID: String
    let totalChunks: UInt32
    let chunkSize: UInt32
    let originalSize: UInt64
    let compressedSize: UInt64
    let compressionRatio: Double
}

struct PhotoTransferSession: Codable, Equatable {
    let metadata: PhotoMetadata
    var receivedChunks: Set<UInt32>
    var status: TransferStatus
    var progress: Double
    var lastActivity: Date
    var lastRetryRequest: Date?
    var errorMessage: String?
    
    var isComplete: Bool {
        return receivedChunks.count == metadata.totalChunks
    }
    
    var progressPercentage: Double {
        return Double(receivedChunks.count) / Double(metadata.totalChunks)
    }
}

struct PhotoChunk: Codable, Equatable {
    let fileID: String
    let chunkIndex: UInt32
    let data: Data
    let isLastChunk: Bool
    
    init(fileID: String, chunkIndex: UInt32, data: Data, isLastChunk: Bool = false) {
        self.fileID = fileID
        self.chunkIndex = chunkIndex
        self.data = data
        self.isLastChunk = isLastChunk
    }
}

struct PhotoTransferAck: Codable, Equatable {
    let fileID: String
    let chunkIndex: UInt32
    let success: Bool
    let errorMessage: String?
    
    init(fileID: String, chunkIndex: UInt32, success: Bool, errorMessage: String? = nil) {
        self.fileID = fileID
        self.chunkIndex = chunkIndex
        self.success = success
        self.errorMessage = errorMessage
    }
}

struct PhotoTransferResume: Codable, Equatable {
    let fileID: String
    let missingChunks: [UInt32]
    let lastReceivedChunk: UInt32?
    
    init(fileID: String, missingChunks: [UInt32], lastReceivedChunk: UInt32? = nil) {
        self.fileID = fileID
        self.missingChunks = missingChunks
        self.lastReceivedChunk = lastReceivedChunk
    }
}

struct PhotoTransferComplete: Codable, Equatable {
    let fileID: String
    
    init(fileID: String) {
        self.fileID = fileID
    }
}

struct PhotoTransferCancel: Codable, Equatable {
    let fileID: String
    
    init(fileID: String) {
        self.fileID = fileID
    }
}

struct PhotoTransferProgress: Codable, Equatable {
    let fileID: String
    let progress: Double
    let bytesTransferred: UInt64
    let totalBytes: UInt64
    let chunksReceived: UInt32
    let totalChunks: UInt32
}

struct PhotoRetryRequest: Codable, Equatable {
    let fileID: String
    let missingChunks: [UInt32]
    
    init(fileID: String, missingChunks: [UInt32]) {
        self.fileID = fileID
        self.missingChunks = missingChunks
    }
}

struct PhotoTransferError: Codable, Equatable {
    let fileID: String
    let errorMessage: String
    
    init(fileID: String, errorMessage: String) {
        self.fileID = fileID
        self.errorMessage = errorMessage
    }
}

protocol BitchatDelegate: AnyObject {
    func didReceiveMessage(_ message: BitchatMessage)
    func didConnectToPeer(_ peerID: String)
    func didDisconnectFromPeer(_ peerID: String)
    func didUpdatePeerList(_ peers: [String])
    func didReceiveChannelLeave(_ channel: String, from peerID: String)
    func didReceivePasswordProtectedChannelAnnouncement(_ channel: String, isProtected: Bool, creatorID: String?, keyCommitment: String?)
    func didReceiveChannelRetentionAnnouncement(_ channel: String, enabled: Bool, creatorID: String?)
    func decryptChannelMessage(_ encryptedContent: Data, channel: String) -> String?
    
    // Optional method to check if a fingerprint belongs to a favorite peer
    func isFavorite(fingerprint: String) -> Bool
    
    // Delivery confirmation methods
    func didReceiveDeliveryAck(_ ack: DeliveryAck)
    func didReceiveReadReceipt(_ receipt: ReadReceipt)
    func didUpdateMessageDeliveryStatus(_ messageID: String, status: DeliveryStatus)
    
    // File Transfer Protocol callbacks
    func didReceiveFileTransferStart(_ metadata: FileMetadata, from peerID: String)
    func didReceiveFileChunk(_ chunk: FileChunk, from peerID: String)
    func didReceiveFileTransferComplete(_ fileID: String, from peerID: String)
    func didReceiveFileTransferCancel(_ fileID: String, from peerID: String)
    func didReceiveFileTransferError(_ fileID: String, error: String, from peerID: String)
    
    // Photo Transfer Delegate Methods
    func didReceivePhotoTransferStart(_ metadata: PhotoMetadata, from peerID: String) -> Bool
    func didReceivePhotoChunk(_ chunk: PhotoChunk, from peerID: String)
    func didReceivePhotoTransferComplete(_ fileID: String, from peerID: String)
    func didReceivePhotoTransferCancel(_ fileID: String, from peerID: String)
    func didReceivePhotoTransferError(_ fileID: String, error: String, from peerID: String)
    func getPhotoStoragePath(for fileID: String, fileName: String) -> URL?
    func didUpdateFileTransferProgress(_ progress: FileTransferProgress, from peerID: String)
    
    // File transfer management
    func shouldAcceptFileTransfer(_ metadata: FileMetadata, from peerID: String) -> Bool
    func getFileStoragePath(for fileID: String, fileName: String) -> URL?
}

// Provide default implementation to make it effectively optional
extension BitchatDelegate {
    func isFavorite(fingerprint: String) -> Bool {
        return false
    }
    
    func didReceiveChannelLeave(_ channel: String, from peerID: String) {
        // Default empty implementation
    }
    
    func didReceivePasswordProtectedChannelAnnouncement(_ channel: String, isProtected: Bool, creatorID: String?, keyCommitment: String?) {
        // Default empty implementation
    }
    
    func didReceiveChannelRetentionAnnouncement(_ channel: String, enabled: Bool, creatorID: String?) {
        // Default empty implementation
    }
    
    func decryptChannelMessage(_ encryptedContent: Data, channel: String) -> String? {
        // Default returns nil (unable to decrypt)
        return nil
    }
    
    func didReceiveDeliveryAck(_ ack: DeliveryAck) {
        // Default empty implementation
    }
    
    func didReceiveReadReceipt(_ receipt: ReadReceipt) {
        // Default empty implementation
    }
    
    func didUpdateMessageDeliveryStatus(_ messageID: String, status: DeliveryStatus) {
        // Default empty implementation
    }
    
    // File Transfer Protocol default implementations
    func didReceiveFileTransferStart(_ metadata: FileMetadata, from peerID: String) {
        // Default empty implementation
    }
    
    func didReceiveFileChunk(_ chunk: FileChunk, from peerID: String) {
        // Default empty implementation
    }
    
    func didReceiveFileTransferComplete(_ fileID: String, from peerID: String) {
        // Default empty implementation
    }
    
    func didReceiveFileTransferCancel(_ fileID: String, from peerID: String) {
        // Default empty implementation
    }
    
    func didReceiveFileTransferError(_ fileID: String, error: String, from peerID: String) {
        // Default empty implementation
    }
    
    func didUpdateFileTransferProgress(_ progress: FileTransferProgress, from peerID: String) {
        // Default empty implementation
    }
    
    func shouldAcceptFileTransfer(_ metadata: FileMetadata, from peerID: String) -> Bool {
        // Default implementation: accept all file transfers
        return true
    }
    
    func getFileStoragePath(for fileID: String, fileName: String) -> URL? {
        // Default implementation: store in Documents directory
        guard let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return nil
        }
        return documentsPath.appendingPathComponent(fileName)
    }
}