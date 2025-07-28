//
// FileTransferView.swift
// bitchat
//
// This is free and unencumbered software released into the public domain.
// For more information, see <https://unlicense.org>
//

import SwiftUI
import UniformTypeIdentifiers

struct FileTransferView: View {
    @StateObject private var fileTransferService = FileTransferService.shared
    @State private var showingFilePicker = false
    @State private var selectedFileURL: URL?
    @State private var transferMessage = ""
    @State private var showingAlert = false
    @State private var alertMessage = ""
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // File Selection Section
                VStack(alignment: .leading, spacing: 10) {
                    Text("Send File")
                        .font(.headline)
                    
                    Button(action: {
                        showingFilePicker = true
                    }) {
                        HStack {
                            Image(systemName: "doc.badge.plus")
                            Text("Select File")
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                    }
                    
                    if let selectedFileURL = selectedFileURL {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Selected File:")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            Text(selectedFileURL.lastPathComponent)
                                .font(.body)
                                .fontWeight(.medium)
                            
                            if let fileSize = getFileSize(url: selectedFileURL) {
                                Text("Size: \(formatFileSize(fileSize))")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding()
                        .background(Color.gray.opacity(0.1))
                        .cornerRadius(8)
                    }
                }
                
                // Message Input
                VStack(alignment: .leading, spacing: 10) {
                    Text("Message (Optional)")
                        .font(.headline)
                    
                    TextField("Add a message with your file...", text: $transferMessage)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                }
                
                // Send Button
                Button(action: sendFile) {
                    HStack {
                        Image(systemName: "paperplane.fill")
                        Text("Send File")
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(selectedFileURL != nil ? Color.green : Color.gray)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                }
                .disabled(selectedFileURL == nil)
                
                // Active Transfers
                if !fileTransferService.activeTransfers.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Active Transfers")
                            .font(.headline)
                        
                        ScrollView {
                            LazyVStack(spacing: 10) {
                                ForEach(Array(fileTransferService.activeTransfers.keys), id: \.self) { fileID in
                                    if let session = fileTransferService.activeTransfers[fileID] {
                                        TransferProgressView(session: session)
                                    }
                                }
                            }
                        }
                        .frame(maxHeight: 200)
                    }
                }
                
                // Completed Transfers
                if !fileTransferService.completedTransfers.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Completed Transfers")
                            .font(.headline)
                        
                        ScrollView {
                            LazyVStack(spacing: 10) {
                                ForEach(Array(fileTransferService.completedTransfers.keys), id: \.self) { fileID in
                                    if let session = fileTransferService.completedTransfers[fileID] {
                                        TransferCompleteView(session: session)
                                    }
                                }
                            }
                        }
                        .frame(maxHeight: 150)
                    }
                }
                
                // Failed Transfers
                if !fileTransferService.failedTransfers.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Failed Transfers")
                            .font(.headline)
                        
                        ScrollView {
                            LazyVStack(spacing: 10) {
                                ForEach(Array(fileTransferService.failedTransfers.keys), id: \.self) { fileID in
                                    if let session = fileTransferService.failedTransfers[fileID] {
                                        TransferFailedView(session: session) {
                                            fileTransferService.resumeTransfer(fileID: fileID)
                                        }
                                    }
                                }
                            }
                        }
                        .frame(maxHeight: 150)
                    }
                }
                
                Spacer()
            }
            .padding()
            .navigationTitle("File Transfer")
            .fileImporter(
                isPresented: $showingFilePicker,
                allowedContentTypes: [.data, .image, .audio, .video, .text],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        selectedFileURL = url
                    }
                case .failure(let error):
                    alertMessage = "Failed to select file: \(error.localizedDescription)"
                    showingAlert = true
                }
            }
            .alert(alertMessage.contains("Error") || alertMessage.contains("Failed") ? "Error" : "Success", isPresented: $showingAlert) {
                Button("OK") { }
            } message: {
                Text(alertMessage)
            }
        }
    }
    
    private func sendFile() {
        guard let fileURL = selectedFileURL else { return }
        
        // Handle security-scoped URL
        let success = fileURL.startAccessingSecurityScopedResource()
        defer {
            if success {
                fileURL.stopAccessingSecurityScopedResource()
            }
        }
        
        fileTransferService.sendFile(fileURL, withMessage: transferMessage)
        
        // Reset UI
        selectedFileURL = nil
        transferMessage = ""
        
        alertMessage = "File transfer started!"
        showingAlert = true
    }
    
    private func getFileSize(url: URL) -> Int64? {
        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
            return attributes[.size] as? Int64
        } catch {
            return nil
        }
    }
    
    private func formatFileSize(_ size: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: size)
    }
}

struct TransferProgressView: View {
    let session: FileTransferSession
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(session.metadata.fileName)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Spacer()
                
                Text(session.status.displayText)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            ProgressView(value: session.progressPercentage)
                .progressViewStyle(LinearProgressViewStyle())
            
            HStack {
                Text("\(session.receivedChunks.count)/\(session.metadata.totalChunks) chunks")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Text("\(Int(session.progressPercentage * 100))%")
                    .font(.caption)
                    .fontWeight(.medium)
            }
        }
        .padding()
        .background(Color.blue.opacity(0.1))
        .cornerRadius(8)
    }
}

struct TransferCompleteView: View {
    let session: FileTransferSession
    
    var body: some View {
        HStack {
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
            
            VStack(alignment: .leading) {
                Text(session.metadata.fileName)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text("Completed")
                    .font(.caption)
                    .foregroundColor(.green)
            }
            
            Spacer()
            
            Text(formatFileSize(session.metadata.fileSize))
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color.green.opacity(0.1))
        .cornerRadius(8)
    }
    
    private func formatFileSize(_ size: UInt64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(size))
    }
}

struct TransferFailedView: View {
    let session: FileTransferSession
    let onResume: () -> Void
    
    var body: some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(.orange)
            
            VStack(alignment: .leading) {
                Text(session.metadata.fileName)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text(session.status.displayText)
                    .font(.caption)
                    .foregroundColor(.orange)
            }
            
            Spacer()
            
            Button("Resume") {
                onResume()
            }
            .font(.caption)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(4)
        }
        .padding()
        .background(Color.orange.opacity(0.1))
        .cornerRadius(8)
    }
}

#Preview {
    FileTransferView()
} 