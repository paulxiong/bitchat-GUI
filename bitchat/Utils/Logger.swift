//
// Logger.swift
// bitchat
//
// This is free and unencumbered software released into the public domain.
// For more information, see <https://unlicense.org>
//

import Foundation
import os.log

/// Log categories for different parts of the application
enum LogCategory: String, CaseIterable {
    case bluetooth = "BLUETOOTH"
    case fileTransfer = "FILE_TRANSFER"
    case photoTransfer = "PHOTO_TRANSFER"
    case encryption = "ENCRYPTION"
    case mesh = "MESH"
    case performance = "PERFORMANCE"
    case network = "NETWORK"
    case storage = "STORAGE"
    case app = "APP"
    case debug = "DEBUG"
    
    var emoji: String {
        switch self {
        case .bluetooth: return "📡"
        case .fileTransfer: return "📁"
        case .photoTransfer: return "📸"
        case .encryption: return "🔐"
        case .mesh: return "🕸️"
        case .performance: return "⚡"
        case .network: return "🌐"
        case .storage: return "💾"
        case .app: return "📱"
        case .debug: return "🔍"
        }
    }
}

/// Log levels for filtering
enum LogLevel: String, CaseIterable, Comparable {
    case debug = "DEBUG"
    case info = "INFO"
    case warning = "WARNING"
    case error = "ERROR"
    
    var emoji: String {
        switch self {
        case .debug: return "🔍"
        case .info: return "ℹ️"
        case .warning: return "⚠️"
        case .error: return "❌"
        }
    }
    
    static func < (lhs: LogLevel, rhs: LogLevel) -> Bool {
        let order: [LogLevel] = [.debug, .info, .warning, .error]
        return order.firstIndex(of: lhs)! < order.firstIndex(of: rhs)!
    }
}

/// Performance measurement utility
class PerformanceTimer {
    private let startTime: CFAbsoluteTime
    private let operation: String
    private let category: LogCategory
    
    init(operation: String, category: LogCategory) {
        self.startTime = CFAbsoluteTimeGetCurrent()
        self.operation = operation
        self.category = category
        Logger.log(.info, category: category, "⏱️ Starting: \(operation)")
    }
    
    func finish() {
        let duration = CFAbsoluteTimeGetCurrent() - startTime
        Logger.log(.info, category: category, "⏱️ Completed: \(operation) in \(String(format: "%.3f", duration))s")
    }
    
    func checkpoint(_ name: String) {
        let duration = CFAbsoluteTimeGetCurrent() - startTime
        Logger.log(.debug, category: category, "⏱️ Checkpoint: \(operation) - \(name) at \(String(format: "%.3f", duration))s")
    }
}

/// Main logging utility
class Logger {
    static let shared = Logger()
    
    // Configuration
    private var enabledCategories: Set<LogCategory> = Set(LogCategory.allCases)
    private var minimumLogLevel: LogLevel = .debug
    private var enablePerformanceLogging = true
    private var enableFileLogging = false
    private var logFileURL: URL?
    
    // Performance tracking
    private var performanceMetrics: [String: [TimeInterval]] = [:]
    private let metricsLock = NSLock()
    
    private init() {
        setupLogFile()
        loadConfiguration()
    }
    
    // MARK: - Configuration
    
    /// Enable/disable specific log categories
    func setEnabledCategories(_ categories: Set<LogCategory>) {
        enabledCategories = categories
        saveConfiguration()
    }
    
    /// Set minimum log level
    func setMinimumLogLevel(_ level: LogLevel) {
        minimumLogLevel = level
        saveConfiguration()
    }
    
    /// Enable/disable performance logging
    func setPerformanceLogging(_ enabled: Bool) {
        enablePerformanceLogging = enabled
        saveConfiguration()
    }
    
    /// Enable/disable file logging
    func setFileLogging(_ enabled: Bool) {
        enableFileLogging = enabled
        saveConfiguration()
    }
    
    // MARK: - Logging Methods
    
    /// Main logging method
    static func log(_ level: LogLevel, category: LogCategory, _ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        shared.log(level, category: category, message, file: file, function: function, line: line)
    }
    
    /// Convenience methods for different levels
    static func debug(_ category: LogCategory, _ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(.debug, category: category, message, file: file, function: function, line: line)
    }
    
    static func info(_ category: LogCategory, _ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(.info, category: category, message, file: file, function: function, line: line)
    }
    
    static func warning(_ category: LogCategory, _ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(.warning, category: category, message, file: file, function: function, line: line)
    }
    
    static func error(_ category: LogCategory, _ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(.error, category: category, message, file: file, function: function, line: line)
    }
    
    /// Performance logging
    static func performance(_ operation: String, category: LogCategory = .performance) -> PerformanceTimer {
        return PerformanceTimer(operation: operation, category: category)
    }
    
    /// Log performance metric
    static func logMetric(_ name: String, value: TimeInterval, category: LogCategory = .performance) {
        shared.logMetric(name, value: value, category: category)
    }
    
    // MARK: - Private Implementation
    
    private func log(_ level: LogLevel, category: LogCategory, _ message: String, file: String, function: String, line: Int) {
        // Check if logging is enabled for this category and level
        guard enabledCategories.contains(category) && level >= minimumLogLevel else {
            return
        }
        
        let timestamp = DateFormatter.logFormatter.string(from: Date())
        let fileName = URL(fileURLWithPath: file).lastPathComponent
        let logMessage = "\(timestamp) \(level.emoji) \(category.emoji) [\(category.rawValue)] [\(level.rawValue)] \(fileName):\(line) \(function) - \(message)"
        
        // Console output
        print(logMessage)
        
        // File logging
        if enableFileLogging {
            writeToFile(logMessage)
        }
    }
    
    private func logMetric(_ name: String, value: TimeInterval, category: LogCategory) {
        guard enablePerformanceLogging else { return }
        
        metricsLock.lock()
        defer { metricsLock.unlock() }
        
        if performanceMetrics[name] == nil {
            performanceMetrics[name] = []
        }
        performanceMetrics[name]?.append(value)
        
        // Keep only last 100 measurements
        if performanceMetrics[name]?.count ?? 0 > 100 {
            performanceMetrics[name] = Array(performanceMetrics[name]!.suffix(100))
        }
        
        Logger.log(.debug, category: category, "📊 Metric: \(name) = \(String(format: "%.3f", value))s")
    }
    
    // MARK: - File Logging
    
    private func setupLogFile() {
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        logFileURL = documentsPath.appendingPathComponent("bitchat.log")
    }
    
    private func writeToFile(_ message: String) {
        guard let logFileURL = logFileURL else { return }
        
        let logEntry = message + "\n"
        
        if let data = logEntry.data(using: .utf8) {
            if FileManager.default.fileExists(atPath: logFileURL.path) {
                if let fileHandle = try? FileHandle(forWritingTo: logFileURL) {
                    fileHandle.seekToEndOfFile()
                    fileHandle.write(data)
                    fileHandle.closeFile()
                }
            } else {
                try? data.write(to: logFileURL)
            }
        }
    }
    
    // MARK: - Configuration Persistence
    
    private func saveConfiguration() {
        let config: [String: Any] = [
            "enabledCategories": Array(enabledCategories.map { $0.rawValue }),
            "minimumLogLevel": minimumLogLevel.rawValue,
            "enablePerformanceLogging": enablePerformanceLogging,
            "enableFileLogging": enableFileLogging
        ]
        
        UserDefaults.standard.set(config, forKey: "LoggerConfiguration")
    }
    
    private func loadConfiguration() {
        guard let config = UserDefaults.standard.dictionary(forKey: "LoggerConfiguration") else {
            return
        }
        
        if let categoryStrings = config["enabledCategories"] as? [String] {
            enabledCategories = Set(categoryStrings.compactMap { LogCategory(rawValue: $0) })
        }
        
        if let levelString = config["minimumLogLevel"] as? String,
           let level = LogLevel(rawValue: levelString) {
            minimumLogLevel = level
        }
        
        enablePerformanceLogging = config["enablePerformanceLogging"] as? Bool ?? true
        enableFileLogging = config["enableFileLogging"] as? Bool ?? false
    }
    
    // MARK: - Analytics
    
    /// Get performance statistics
    func getPerformanceStats() -> [String: [String: Any]] {
        metricsLock.lock()
        defer { metricsLock.unlock() }
        
        var stats: [String: [String: Any]] = [:]
        
        for (name, values) in performanceMetrics {
            guard !values.isEmpty else { continue }
            
            let sorted = values.sorted()
            let count = values.count
            let min = sorted.first!
            let max = sorted.last!
            let avg = values.reduce(0, +) / Double(count)
            let median = count % 2 == 0 ? (sorted[count/2 - 1] + sorted[count/2]) / 2 : sorted[count/2]
            
            stats[name] = [
                "count": count,
                "min": min,
                "max": max,
                "average": avg,
                "median": median,
                "p95": sorted[Int(Double(count) * 0.95)]
            ]
        }
        
        return stats
    }
    
    /// Clear performance metrics
    func clearPerformanceMetrics() {
        metricsLock.lock()
        defer { metricsLock.unlock() }
        performanceMetrics.removeAll()
    }
    
    /// Export logs to file
    func exportLogs() -> URL? {
        return logFileURL
    }
}

// MARK: - Extensions

extension DateFormatter {
    static let logFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        return formatter
    }()
}

// MARK: - Convenience Extensions

extension Logger {
    /// Log network performance
    static func network(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(.info, category: .network, message, file: file, function: function, line: line)
    }
    
    /// Log Bluetooth operations
    static func bluetooth(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(.info, category: .bluetooth, message, file: file, function: function, line: line)
    }
    
    /// Log file transfer operations
    static func fileTransfer(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(.info, category: .fileTransfer, message, file: file, function: function, line: line)
    }
    
    /// Log photo transfer operations
    static func photoTransfer(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(.info, category: .photoTransfer, message, file: file, function: function, line: line)
    }
    
    /// Log encryption operations
    static func encryption(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(.info, category: .encryption, message, file: file, function: function, line: line)
    }
}
