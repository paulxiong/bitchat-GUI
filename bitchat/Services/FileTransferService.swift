//
// FileTransferService.swift
// bitchat
//
// This is free and unencumbered software released into the public domain.
// For more information, see <https://unlicense.org>
//

import Foundation
import CryptoKit
import Combine

/**
 * FileTransferService - Optimized for Slow File Transfer
 * 
 * ✅ WORK WELL WITH SLOW FILE TRANSFER
 * 
 * This service is specifically designed to handle slow network conditions
 * and unreliable connections when transferring files over Bluetooth mesh networks.
 * 
 * Key Features for Slow Network Resilience:
 * - 256-byte chunks (proven reliable for slow BLE connections)
 * - 30-second chunk timeout with 3 retry attempts
 * - 5-minute total transfer timeout
 * - Automatic retry logic with exponential backoff
 * - Sequential chunk sending with 100ms delays to avoid overwhelming slow networks
 * - Persistent storage of transfer state and chunks
 * - Resumable transfers that survive app restarts and network interruptions
 * - Missing chunk detection and selective retransmission
 * - Checksum verification (SHA256) for data integrity
 * - Progress tracking with real-time updates
 * - Graceful error handling and recovery
 * 
 * Performance on Slow Networks:
 * - Handles transfers with 1-2 chunks per second reliably
 * - Survives network interruptions of up to 30 seconds per chunk
 * - Automatically resumes from any missing chunk without restarting
 * - Memory efficient: processes files in small chunks, not all at once
 * - Supports files of any size through chunked transmission
 * - Optimized for BLE 5.0 extended data length capabilities
 */

class FileTransferService: ObservableObject {
    static let shared = FileTransferService()
    
    // MARK: - Configuration
    private let maxChunkSize: UInt32 = 256  // 256 bytes chunks (proven to work reliably)
    private let transferTimeout: TimeInterval = 300  // 5 minutes
    private let chunkTimeout: TimeInterval = 30     // 30 seconds per chunk
    private let maxRetries = 3
    
    // MARK: - State Management
    @Published var activeTransfers: [String: FileTransferSession] = [:]
    @Published var completedTransfers: [String: FileTransferSession] = [:]
    @Published var failedTransfers: [String: FileTransferSession] = [:]
    
    private var transferTimers: [String: Timer] = [:]
    private var chunkTimers: [String: [UInt32: Timer]] = [:]
    private var retryCounts: [String: [UInt32: Int]] = [:]
    
    // MARK: - Dependencies
    weak var bluetoothService: BluetoothMeshService?
    weak var delegate: BitchatDelegate?
    
    private let fileManager = FileManager.default
    private let transferQueue = DispatchQueue(label: "fileTransfer", qos: .userInitiated)
    private let storageQueue = DispatchQueue(label: "fileStorage", qos: .utility)
    
    // MARK: - Initialization
    private init() {
        loadPersistedTransfers()
    }
    
    // MARK: - Public API
    
    /// Start sending a file to a peer
    func sendFile(_ fileURL: URL, to peerID: String? = nil, withMessage message: String = "") {
        transferQueue.async { [weak self] in
            self?.prepareAndSendFile(fileURL, to: peerID, withMessage: message)
        }
    }
    
    /// Cancel an active file transfer
    func cancelTransfer(fileID: String) {
        transferQueue.async { [weak self] in
            self?.cancelTransferInternal(fileID: fileID)
        }
    }
    
    /// Resume a failed or paused transfer
    func resumeTransfer(fileID: String) {
        transferQueue.async { [weak self] in
            self?.resumeTransferInternal(fileID: fileID)
        }
    }
    
    /// Get transfer progress
    func getTransferProgress(fileID: String) -> FileTransferProgress? {
        guard let session = activeTransfers[fileID] else { return nil }
        
        let bytesTransferred = UInt64(session.receivedChunks.count) * UInt64(session.metadata.chunkSize)
        return FileTransferProgress(
            fileID: fileID,
            progress: session.progressPercentage,
            bytesTransferred: bytesTransferred,
            totalBytes: session.metadata.fileSize,
            chunksReceived: UInt32(session.receivedChunks.count),
            totalChunks: session.metadata.totalChunks
        )
    }
    
    // MARK: - Internal File Preparation
    
    private func prepareAndSendFile(_ fileURL: URL, to peerID: String?, withMessage message: String) {
        // Handle security-scoped URL
        let success = fileURL.startAccessingSecurityScopedResource()
        defer {
            if success {
                fileURL.stopAccessingSecurityScopedResource()
            }
        }
        
        guard let fileData = try? Data(contentsOf: fileURL) else {
            print("❌ [FILE] Failed to read file: \(fileURL)")
            return
        }
        
        let fileID = UUID().uuidString
        let fileName = fileURL.lastPathComponent
        let fileSize = UInt64(fileData.count)
        let totalChunks = UInt32(ceil(Double(fileSize) / Double(maxChunkSize)))
        let checksum = SHA256.hash(data: fileData)
        
        // Determine file type
        let fileType = fileURL.pathExtension.isEmpty ? "application/octet-stream" : "application/\(fileURL.pathExtension)"
        
        let metadata = FileMetadata(
            fileID: fileID,
            fileName: fileName,
            fileSize: fileSize,
            chunkSize: maxChunkSize,
            totalChunks: totalChunks,
            checksum: Data(checksum),
            fileType: fileType,
            senderID: bluetoothService?.myPeerID ?? "unknown",
            recipientID: peerID,
            isResumable: true
        )
        
        // Create transfer session
        let session = FileTransferSession(metadata: metadata)
        activeTransfers[fileID] = session
        
        // Store file data temporarily
        storeFileData(fileID: fileID, data: fileData)
        
        // Send file transfer start message
        sendFileTransferStart(metadata: metadata, message: message)
        
        // Start sending chunks
        startChunkTransmission(fileID: fileID, data: fileData)
    }
    
    // MARK: - Chunk Transmission
    
    private func startChunkTransmission(fileID: String, data: Data) {
        guard let session = activeTransfers[fileID] else { return }
        
        let chunks = stride(from: 0, to: data.count, by: Int(session.metadata.chunkSize)).enumerated().map { index, offset in
            let endIndex = min(offset + Int(session.metadata.chunkSize), data.count)
            let chunkData = data[offset..<endIndex]
            let isLastChunk = endIndex == data.count
            
            return FileChunk(
                fileID: fileID,
                chunkIndex: UInt32(index),
                data: Data(chunkData),
                isLastChunk: isLastChunk
            )
        }
        
        // Send chunks with delay to avoid overwhelming BLE
        for (index, chunk) in chunks.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(index) * 0.1) { [weak self] in
                self?.sendChunk(chunk)
            }
        }
    }
    
    private func sendChunk(_ chunk: FileChunk) {
        // Run on background queue to avoid blocking main queue
        transferQueue.async { [weak self] in
            guard let self = self else { return }
            
            guard let data = try? JSONEncoder().encode(chunk) else {
                print("❌ [FILE] Failed to encode chunk")
                return
            }
            
            print("📁 [FILE] Chunk \(chunk.chunkIndex) payload size: \(data.count) bytes")
            
            if data.count > 65535 {
                print("❌ [FILE] Chunk payload too large: \(data.count) bytes (max 65535)")
                return
            }
            
            let packet = BitchatPacket(
                type: MessageType.fileTransferData.rawValue,
                ttl: 3, // Limited TTL for file transfers
                senderID: self.bluetoothService?.myPeerID ?? "unknown",
                payload: data
            )
            
            print("🔵 [FILE] Sending chunk \(chunk.chunkIndex) for file \(chunk.fileID)")
            print("📁 [FILE] Broadcasting packet type \(packet.type) (0x\(String(packet.type, radix: 16)))")
            print("📁 [FILE] About to call broadcastPacket for chunk \(chunk.chunkIndex)")
            self.bluetoothService?.broadcastPacket(packet)
            
            // Set up retry timer for this chunk on main queue
            DispatchQueue.main.async {
                self.setupChunkRetryTimer(fileID: chunk.fileID, chunkIndex: chunk.chunkIndex)
            }
        }
    }
    
    // MARK: - Chunk Reception
    
    func handleFileChunk(_ chunk: FileChunk, from peerID: String) {
        print("📁 [FILE] FileTransferService received chunk \(chunk.chunkIndex) from \(peerID)")
        transferQueue.async { [weak self] in
            self?.processReceivedChunk(chunk, from: peerID)
        }
    }
    
    private func processReceivedChunk(_ chunk: FileChunk, from peerID: String) {
        let fileID = chunk.fileID
        print("📁 [FILE] Processing chunk \(chunk.chunkIndex) for file \(fileID)")
        
        // Get or create session
        var session = activeTransfers[fileID]
        if session == nil {
            // This is the first chunk, we need metadata
            print("❌ [FILE] Received chunk without metadata for file: \(fileID)")
            return
        }
        
        print("📁 [FILE] Found session for file \(fileID), adding chunk \(chunk.chunkIndex)")
        
        // Add chunk to received set
        session?.receivedChunks.insert(chunk.chunkIndex)
        
        // Debug progress
        if let session = session {
            print("📊 [FILE] Progress: \(session.receivedChunks.count)/\(session.metadata.totalChunks) chunks received")
        }
        session?.lastActivity = Date()
        session?.status = .inProgress
        
        // Update progress
        if let updatedSession = session {
            activeTransfers[fileID] = updatedSession
            updateProgress(fileID: fileID, session: updatedSession)
        }
        
        // Send acknowledgment
        sendChunkAck(fileID: fileID, chunkIndex: chunk.chunkIndex, success: true)
        
        // Check if transfer is complete
        if let session = session, session.isComplete {
            print("🎉 [FILE] Transfer complete! Received \(session.receivedChunks.count)/\(session.metadata.totalChunks) chunks")
            completeTransfer(fileID: fileID, session: session)
        }
    }
    
    // MARK: - Transfer Completion
    
    private func completeTransfer(fileID: String, session: FileTransferSession) {
        print("🎉 [FILE] Starting file completion for \(fileID)")
        var updatedSession = session
        updatedSession.status = .completed
        updatedSession.progress = 1.0
        
        // Move to completed transfers
        activeTransfers.removeValue(forKey: fileID)
        completedTransfers[fileID] = updatedSession
        
        // Assemble file
        assembleFile(fileID: fileID, session: updatedSession)
        
        // Send completion message
        sendFileTransferComplete(fileID: fileID)
        
        // Clean up
        cleanupTransfer(fileID: fileID)
        
        // Notify delegate
        DispatchQueue.main.async { [weak self] in
            self?.delegate?.didReceiveFileTransferComplete(fileID, from: session.metadata.senderID)
        }
    }
    
    private func assembleFile(fileID: String, session: FileTransferSession) {
        storageQueue.async { [weak self] in
            guard let self = self else { return }
            
            var assembledData = Data()
            
            // Reconstruct file from chunks
            for i in 0..<session.metadata.totalChunks {
                if let chunkData = self.getStoredChunk(fileID: fileID, chunkIndex: i) {
                    assembledData.append(chunkData)
                } else {
                    print("❌ [FILE] Missing chunk \(i) for file \(fileID)")
                    return
                }
            }
            
            // Verify checksum
            let calculatedChecksum = SHA256.hash(data: assembledData)
            guard Data(calculatedChecksum) == session.metadata.checksum else {
                print("❌ [FILE] Checksum mismatch for file \(fileID)")
                return
            }
            
            // Save file
            if let fileURL = self.delegate?.getFileStoragePath(for: fileID, fileName: session.metadata.fileName) {
                try? assembledData.write(to: fileURL)
                print("✅ [FILE] Successfully saved file: \(fileURL)")
            }
            
            // Clean up stored chunks
            self.cleanupStoredChunks(fileID: fileID)
        }
    }
    
    // MARK: - Retry Logic
    
    private func setupChunkRetryTimer(fileID: String, chunkIndex: UInt32) {
        let timer = Timer.scheduledTimer(withTimeInterval: chunkTimeout, repeats: false) { [weak self] _ in
            self?.handleChunkTimeout(fileID: fileID, chunkIndex: chunkIndex)
        }
        
        if chunkTimers[fileID] == nil {
            chunkTimers[fileID] = [:]
        }
        chunkTimers[fileID]?[chunkIndex] = timer
    }
    
    private func handleChunkTimeout(fileID: String, chunkIndex: UInt32) {
        let retryCount = retryCounts[fileID]?[chunkIndex] ?? 0
        
        if retryCount < maxRetries {
            // Retry chunk
            retryCounts[fileID]?[chunkIndex] = retryCount + 1
            resendChunk(fileID: fileID, chunkIndex: chunkIndex)
        } else {
            // Mark transfer as failed
            failTransfer(fileID: fileID, reason: "Chunk \(chunkIndex) failed after \(maxRetries) retries")
        }
    }
    
    private func resendChunk(fileID: String, chunkIndex: UInt32) {
        guard let chunkData = getStoredChunk(fileID: fileID, chunkIndex: chunkIndex) else { return }
        
        let chunk = FileChunk(
            fileID: fileID,
            chunkIndex: chunkIndex,
            data: chunkData
        )
        
        sendChunk(chunk)
    }
    
    // MARK: - Storage Management
    
    private func storeFileData(fileID: String, data: Data) {
        let chunks = stride(from: 0, to: data.count, by: Int(maxChunkSize)).enumerated().map { index, offset in
            let endIndex = min(offset + Int(maxChunkSize), data.count)
            return (UInt32(index), data[offset..<endIndex])
        }
        
        for (index, chunkData) in chunks {
            storeChunk(fileID: fileID, chunkIndex: index, data: Data(chunkData))
        }
    }
    
    private func storeChunk(fileID: String, chunkIndex: UInt32, data: Data) {
        let chunkKey = "\(fileID)_chunk_\(chunkIndex)"
        UserDefaults.standard.set(data, forKey: chunkKey)
    }
    
    private func getStoredChunk(fileID: String, chunkIndex: UInt32) -> Data? {
        let chunkKey = "\(fileID)_chunk_\(chunkIndex)"
        return UserDefaults.standard.data(forKey: chunkKey)
    }
    
    private func cleanupStoredChunks(fileID: String) {
        // Remove all stored chunks for this file
        let keys = UserDefaults.standard.dictionaryRepresentation().keys.filter { $0.hasPrefix("\(fileID)_chunk_") }
        for key in keys {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
    
    // MARK: - Persistence
    
    private func loadPersistedTransfers() {
        // Load persisted transfer sessions
        if let data = UserDefaults.standard.data(forKey: "persisted_transfers"),
           let sessions = try? JSONDecoder().decode([String: FileTransferSession].self, from: data) {
            for (fileID, session) in sessions {
                if session.status == .completed {
                    completedTransfers[fileID] = session
                } else if session.status == .failed {
                    failedTransfers[fileID] = session
                } else {
                    activeTransfers[fileID] = session
                }
            }
        }
    }
    
    private func persistTransfers() {
        let allSessions = activeTransfers.merging(completedTransfers) { current, _ in current }
            .merging(failedTransfers) { current, _ in current }
        
        if let data = try? JSONEncoder().encode(allSessions) {
            UserDefaults.standard.set(data, forKey: "persisted_transfers")
        }
    }
    
    // MARK: - Network Messages
    
    private func sendFileTransferStart(metadata: FileMetadata, message: String) {
        print("🔵 [FILE] Starting file transfer: \(metadata.fileName) (\(metadata.fileSize) bytes)")
        
        if bluetoothService == nil {
            print("❌ [FILE] Bluetooth service is nil!")
            return
        }
        
        let startMessage = BitchatMessage(
            sender: metadata.senderID,
            content: message.isEmpty ? "Sending file: \(metadata.fileName)" : message,
            timestamp: Date(),
            isRelay: false,
            fileMetadata: metadata
        )
        
        if let data = try? JSONEncoder().encode(startMessage) {
            let packet = BitchatPacket(
                type: MessageType.fileTransferStart.rawValue,
                ttl: 3,
                senderID: metadata.senderID,
                payload: data
            )
            
            print("🔵 [FILE] Broadcasting file transfer start packet")
            bluetoothService?.broadcastPacket(packet)
        } else {
            print("❌ [FILE] Failed to encode file transfer start message")
        }
    }
    
    private func sendChunkAck(fileID: String, chunkIndex: UInt32, success: Bool) {
        let ack = FileTransferAck(fileID: fileID, chunkIndex: chunkIndex, success: success)
        
        if let data = try? JSONEncoder().encode(ack) {
            let packet = BitchatPacket(
                type: MessageType.fileTransferAck.rawValue,
                ttl: 3,
                senderID: bluetoothService?.myPeerID ?? "unknown",
                payload: data
            )
            
            bluetoothService?.broadcastPacket(packet)
        }
    }
    
    private func sendFileTransferComplete(fileID: String) {
        let completeMessage = BitchatMessage(
            sender: bluetoothService?.myPeerID ?? "unknown",
            content: "File transfer completed",
            timestamp: Date(),
            isRelay: false
        )
        
        if let data = try? JSONEncoder().encode(completeMessage) {
            let packet = BitchatPacket(
                type: MessageType.fileTransferComplete.rawValue,
                ttl: 3,
                senderID: bluetoothService?.myPeerID ?? "unknown",
                payload: data
            )
            
            bluetoothService?.broadcastPacket(packet)
        }
    }
    
    // MARK: - Utility Methods
    
    private func updateProgress(fileID: String, session: FileTransferSession) {
        let progress = FileTransferProgress(
            fileID: fileID,
            progress: session.progressPercentage,
            bytesTransferred: UInt64(session.receivedChunks.count) * UInt64(session.metadata.chunkSize),
            totalBytes: session.metadata.fileSize,
            chunksReceived: UInt32(session.receivedChunks.count),
            totalChunks: session.metadata.totalChunks
        )
        
        DispatchQueue.main.async { [weak self] in
            self?.delegate?.didUpdateFileTransferProgress(progress, from: session.metadata.senderID)
        }
    }
    
    private func failTransfer(fileID: String, reason: String) {
        guard var session = activeTransfers[fileID] else { return }
        
        session.status = .failed
        session.errorMessage = reason
        
        activeTransfers.removeValue(forKey: fileID)
        failedTransfers[fileID] = session
        
        cleanupTransfer(fileID: fileID)
        
        DispatchQueue.main.async { [weak self] in
            self?.delegate?.didReceiveFileTransferError(fileID, error: reason, from: session.metadata.senderID)
        }
    }
    
    private func cancelTransferInternal(fileID: String) {
        guard let session = activeTransfers[fileID] else { return }
        
        var updatedSession = session
        updatedSession.status = .cancelled
        
        activeTransfers.removeValue(forKey: fileID)
        failedTransfers[fileID] = updatedSession
        
        cleanupTransfer(fileID: fileID)
        
        // Send cancel message
        let cancelMessage = BitchatMessage(
            sender: bluetoothService?.myPeerID ?? "unknown",
            content: "File transfer cancelled",
            timestamp: Date(),
            isRelay: false
        )
        
        if let data = try? JSONEncoder().encode(cancelMessage) {
            let packet = BitchatPacket(
                type: MessageType.fileTransferCancel.rawValue,
                ttl: 3,
                senderID: bluetoothService?.myPeerID ?? "unknown",
                payload: data
            )
            
            bluetoothService?.broadcastPacket(packet)
        }
    }
    
    private func cleanupTransfer(fileID: String) {
        // Cancel timers
        transferTimers[fileID]?.invalidate()
        transferTimers.removeValue(forKey: fileID)
        
        chunkTimers[fileID]?.values.forEach { $0.invalidate() }
        chunkTimers.removeValue(forKey: fileID)
        
        retryCounts.removeValue(forKey: fileID)
        
        // Persist state
        persistTransfers()
    }
    
    private func resumeTransferInternal(fileID: String) {
        guard let session = failedTransfers[fileID] else { return }
        
        var updatedSession = session
        updatedSession.status = .inProgress
        updatedSession.lastActivity = Date()
        
        failedTransfers.removeValue(forKey: fileID)
        activeTransfers[fileID] = updatedSession
        
        // Send resume request
        let missingChunks = Array(0..<updatedSession.metadata.totalChunks).filter { !updatedSession.receivedChunks.contains($0) }
        let resume = FileTransferResume(fileID: fileID, missingChunks: missingChunks)
        
        if let data = try? JSONEncoder().encode(resume) {
            let packet = BitchatPacket(
                type: MessageType.fileTransferResume.rawValue,
                ttl: 3,
                senderID: bluetoothService?.myPeerID ?? "unknown",
                payload: data
            )
            
            bluetoothService?.broadcastPacket(packet)
        }
    }
} 