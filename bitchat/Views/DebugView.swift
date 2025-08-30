//
// DebugView.swift
// bitchat
//
// This is free and unencumbered software released into the public domain.
// For more information, see <https://unlicense.org>
//

import SwiftUI

struct DebugView: View {
    @State private var enabledCategories: Set<LogCategory> = Set(LogCategory.allCases)
    @State private var minimumLogLevel: LogLevel = .debug
    @State private var enablePerformanceLogging = true
    @State private var enableFileLogging = false
    @State private var performanceStats: [String: [String: Any]] = [:]
    @State private var showingLogExport = false
    @State private var logExportURL: URL?
    
    var body: some View {
        NavigationView {
            List {
                // Logging Configuration Section
                Section("Logging Configuration") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Log Categories")
                            .font(.headline)
                        
                        ForEach(LogCategory.allCases, id: \.self) { category in
                            HStack {
                                Text(category.emoji)
                                Text(category.rawValue)
                                Spacer()
                                Toggle("", isOn: Binding(
                                    get: { enabledCategories.contains(category) },
                                    set: { isEnabled in
                                        if isEnabled {
                                            enabledCategories.insert(category)
                                        } else {
                                            enabledCategories.remove(category)
                                        }
                                        Logger.shared.setEnabledCategories(enabledCategories)
                                    }
                                ))
                            }
                        }
                    }
                    .padding(.vertical, 5)
                    
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Log Level")
                            .font(.headline)
                        
                        Picker("Minimum Log Level", selection: $minimumLogLevel) {
                            ForEach(LogLevel.allCases, id: \.self) { level in
                                HStack {
                                    Text(level.emoji)
                                    Text(level.rawValue)
                                }
                                .tag(level)
                            }
                        }
                        .pickerStyle(SegmentedPickerStyle())
                        .onChange(of: minimumLogLevel) { newValue in
                            Logger.shared.setMinimumLogLevel(newValue)
                        }
                    }
                    .padding(.vertical, 5)
                    
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Logging Options")
                            .font(.headline)
                        
                        Toggle("Performance Logging", isOn: $enablePerformanceLogging)
                            .onChange(of: enablePerformanceLogging) { newValue in
                                Logger.shared.setPerformanceLogging(newValue)
                            }
                        
                        Toggle("File Logging", isOn: $enableFileLogging)
                            .onChange(of: enableFileLogging) { newValue in
                                Logger.shared.setFileLogging(newValue)
                            }
                    }
                    .padding(.vertical, 5)
                }
                
                // Performance Metrics Section
                Section("Performance Metrics") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Performance Statistics")
                                .font(.headline)
                            Spacer()
                            Button("Refresh") {
                                performanceStats = Logger.shared.getPerformanceStats()
                            }
                            .buttonStyle(.bordered)
                            
                            Button("Clear") {
                                Logger.shared.clearPerformanceMetrics()
                                performanceStats.removeAll()
                            }
                            .buttonStyle(.bordered)
                            .foregroundColor(.red)
                        }
                        
                        if performanceStats.isEmpty {
                            Text("No performance metrics available")
                                .foregroundColor(.secondary)
                                .italic()
                        } else {
                            ForEach(Array(performanceStats.keys.sorted()), id: \.self) { metricName in
                                if let stats = performanceStats[metricName] {
                                    PerformanceMetricView(name: metricName, stats: stats)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 5)
                }
                
                // Log Export Section
                Section("Log Export") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Export Options")
                            .font(.headline)
                        
                        Button("Export Logs to File") {
                            logExportURL = Logger.shared.exportLogs()
                            showingLogExport = true
                        }
                        .buttonStyle(.bordered)
                        .disabled(!enableFileLogging)
                        
                        if enableFileLogging {
                            Text("Logs are being written to file")
                                .foregroundColor(.green)
                                .font(.caption)
                        } else {
                            Text("Enable file logging to export logs")
                                .foregroundColor(.secondary)
                                .font(.caption)
                        }
                    }
                    .padding(.vertical, 5)
                }
                
                // Quick Actions Section
                Section("Quick Actions") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Debug Actions")
                            .font(.headline)
                        
                        Button("Test Performance Logging") {
                            let timer = Logger.performance("Test Operation", category: .performance)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                timer.checkpoint("Halfway")
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                    timer.finish()
                                    performanceStats = Logger.shared.getPerformanceStats()
                                }
                            }
                        }
                        .buttonStyle(.bordered)
                        
                        Button("Test All Categories") {
                            Logger.debug(.bluetooth, "Debug Bluetooth message")
                            Logger.info(.fileTransfer, "Info File Transfer message")
                            Logger.warning(.photoTransfer, "Warning Photo Transfer message")
                            Logger.error(.encryption, "Error Encryption message")
                            Logger.network("Network performance test")
                        }
                        .buttonStyle(.bordered)
                        
                        Button("Enable Only Performance Logging") {
                            enabledCategories = [.performance]
                            Logger.shared.setEnabledCategories(enabledCategories)
                        }
                        .buttonStyle(.bordered)
                        
                        Button("Enable All Categories") {
                            enabledCategories = Set(LogCategory.allCases)
                            Logger.shared.setEnabledCategories(enabledCategories)
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.vertical, 5)
                }
            }
            .navigationTitle("Debug & Logging")
            .navigationBarTitleDisplayMode(.inline)
        }
        .sheet(isPresented: $showingLogExport) {
            if let url = logExportURL {
                LogExportView(logURL: url)
            }
        }
        .onAppear {
            performanceStats = Logger.shared.getPerformanceStats()
        }
    }
}

struct PerformanceMetricView: View {
    let name: String
    let stats: [String: Any]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(name)
                .font(.headline)
                .foregroundColor(.primary)
            
            if let count = stats["count"] as? Int {
                Text("Samples: \(count)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            HStack {
                VStack(alignment: .leading) {
                    if let min = stats["min"] as? TimeInterval {
                        Text("Min: \(String(format: "%.3f", min))s")
                            .font(.caption)
                    }
                    if let max = stats["max"] as? TimeInterval {
                        Text("Max: \(String(format: "%.3f", max))s")
                            .font(.caption)
                    }
                }
                
                Spacer()
                
                VStack(alignment: .trailing) {
                    if let avg = stats["average"] as? TimeInterval {
                        Text("Avg: \(String(format: "%.3f", avg))s")
                            .font(.caption)
                    }
                    if let median = stats["median"] as? TimeInterval {
                        Text("Median: \(String(format: "%.3f", median))s")
                            .font(.caption)
                    }
                }
            }
            
            if let p95 = stats["p95"] as? TimeInterval {
                Text("95th Percentile: \(String(format: "%.3f", p95))s")
                    .font(.caption)
                    .foregroundColor(.orange)
            }
        }
        .padding(.vertical, 2)
    }
}

struct LogExportView: View {
    let logURL: URL
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            VStack {
                Text("Log File Export")
                    .font(.headline)
                    .padding()
                
                Text("Log file location:")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                Text(logURL.path)
                    .font(.caption)
                    .foregroundColor(.primary)
                    .padding()
                    .background(Color.gray.opacity(0.1))
                    .cornerRadius(8)
                
                Text("You can access this file through:")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .padding(.top)
                
                Text("• Files app on iOS")
                    .font(.caption)
                Text("• Finder on macOS")
                    .font(.caption)
                Text("• Xcode Device Console")
                    .font(.caption)
                
                Spacer()
                
                Button("Done") {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .padding()
            }
            .navigationTitle("Log Export")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(trailing: Button("Done") {
                dismiss()
            })
        }
    }
}

#Preview {
    DebugView()
}
