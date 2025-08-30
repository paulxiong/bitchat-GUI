#!/usr/bin/env python3
"""
Logging Migration Helper Script

This script analyzes the bitchat codebase and helps migrate existing print statements
to the new categorized logging system.
"""

import os
import re
import glob
from pathlib import Path

def analyze_print_statements():
    """Analyze all print statements in the codebase and categorize them."""
    
    # Find all Swift files
    swift_files = []
    for root, dirs, files in os.walk('.'):
        if 'bitchat_flutter' in root or '.git' in root or 'build' in root:
            continue
        for file in files:
            if file.endswith('.swift'):
                swift_files.append(os.path.join(root, file))
    
    print(f"Found {len(swift_files)} Swift files")
    
    # Categories based on emoji patterns
    categories = {
        '📡': 'bluetooth',
        '📁': 'fileTransfer', 
        '📸': 'photoTransfer',
        '🔐': 'encryption',
        '🕸️': 'mesh',
        '⚡': 'performance',
        '🌐': 'network',
        '💾': 'storage',
        '📱': 'app',
        '🔍': 'debug',
        '❌': 'error',
        '⚠️': 'warning',
        'ℹ️': 'info'
    }
    
    # Analyze each file
    all_prints = []
    
    for file_path in swift_files:
        try:
            with open(file_path, 'r', encoding='utf-8') as f:
                content = f.read()
                lines = content.split('\n')
                
                for line_num, line in enumerate(lines, 1):
                    if 'print(' in line and not line.strip().startswith('//'):
                        # Extract the print statement
                        print_match = re.search(r'print\("([^"]+)"', line)
                        if print_match:
                            message = print_match.group(1)
                            
                            # Determine category based on emoji
                            category = 'debug'  # default
                            level = 'info'      # default
                            
                            for emoji, cat in categories.items():
                                if emoji in message:
                                    category = cat
                                    break
                            
                            # Determine level based on content
                            if any(word in message.lower() for word in ['error', 'failed', '❌']):
                                level = 'error'
                            elif any(word in message.lower() for word in ['warning', '⚠️']):
                                level = 'warning'
                            elif any(word in message.lower() for word in ['debug', '🔍']):
                                level = 'debug'
                            else:
                                level = 'info'
                            
                            all_prints.append({
                                'file': file_path,
                                'line': line_num,
                                'original': line.strip(),
                                'message': message,
                                'category': category,
                                'level': level
                            })
        except Exception as e:
            print(f"Error reading {file_path}: {e}")
    
    return all_prints

def generate_migration_suggestions(prints):
    """Generate migration suggestions for print statements."""
    
    print("\n=== LOGGING MIGRATION SUGGESTIONS ===\n")
    
    # Group by category
    by_category = {}
    for p in prints:
        cat = p['category']
        if cat not in by_category:
            by_category[cat] = []
        by_category[cat].append(p)
    
    for category, statements in by_category.items():
        print(f"\n--- {category.upper()} CATEGORY ({len(statements)} statements) ---")
        
        for stmt in statements:
            # Generate replacement
            if stmt['level'] == 'error':
                replacement = f"Logger.error(.{category}, \"{stmt['message']}\")"
            elif stmt['level'] == 'warning':
                replacement = f"Logger.warning(.{category}, \"{stmt['message']}\")"
            elif stmt['level'] == 'debug':
                replacement = f"Logger.debug(.{category}, \"{stmt['message']}\")"
            else:
                replacement = f"Logger.info(.{category}, \"{stmt['message']}\")"
            
            print(f"\nFile: {stmt['file']}:{stmt['line']}")
            print(f"Original: {stmt['original']}")
            print(f"Replace with: {replacement}")
    
    # Summary
    print(f"\n=== SUMMARY ===")
    print(f"Total print statements to migrate: {len(prints)}")
    for category, statements in by_category.items():
        print(f"{category}: {len(statements)} statements")

def generate_performance_suggestions():
    """Generate suggestions for adding performance logging."""
    
    print("\n=== PERFORMANCE LOGGING SUGGESTIONS ===\n")
    
    suggestions = [
        {
            'file': 'bitchat/Services/PhotoTransferService.swift',
            'function': 'sendPhoto',
            'suggestion': 'Add performance timer around the entire photo transfer process'
        },
        {
            'file': 'bitchat/Services/FileTransferService.swift', 
            'function': 'sendFile',
            'suggestion': 'Add performance timer around file transfer process'
        },
        {
            'file': 'bitchat/Services/BluetoothMeshService.swift',
            'function': 'broadcastPacket',
            'suggestion': 'Add performance metrics for packet broadcasting'
        },
        {
            'file': 'bitchat/Services/BluetoothMeshService.swift',
            'function': 'handleReceivedPacket',
            'suggestion': 'Add performance metrics for packet processing'
        }
    ]
    
    for suggestion in suggestions:
        print(f"File: {suggestion['file']}")
        print(f"Function: {suggestion['function']}")
        print(f"Suggestion: {suggestion['suggestion']}")
        print()

def main():
    print("Bitchat Logging Migration Helper")
    print("=" * 40)
    
    # Analyze current print statements
    prints = analyze_print_statements()
    
    # Generate migration suggestions
    generate_migration_suggestions(prints)
    
    # Generate performance suggestions
    generate_performance_suggestions()
    
    print("\n=== NEXT STEPS ===")
    print("1. Review the migration suggestions above")
    print("2. Use the DebugView to test logging categories")
    print("3. Gradually replace print statements with Logger calls")
    print("4. Add performance timers to key operations")
    print("5. Use the debug view to monitor performance metrics")

if __name__ == "__main__":
    main()
