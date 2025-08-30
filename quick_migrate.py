#!/usr/bin/env python3
"""
Quick Migration Script for Critical Print Statements

This script automatically migrates the most critical print statements
to the new logging system for better performance debugging.
"""

import os
import re
import shutil
from pathlib import Path

def backup_file(file_path):
    """Create a backup of the file before modifying it."""
    backup_path = file_path + '.backup'
    shutil.copy2(file_path, backup_path)
    print(f"Backed up {file_path} to {backup_path}")

def migrate_photo_transfer_service():
    """Migrate PhotoTransferService.swift print statements."""
    file_path = "bitchat/Services/PhotoTransferService.swift"
    
    if not os.path.exists(file_path):
        print(f"File not found: {file_path}")
        return
    
    backup_file(file_path)
    
    with open(file_path, 'r', encoding='utf-8') as f:
        content = f.read()
    
    # Migration patterns for PhotoTransferService
    replacements = [
        # Performance-critical operations
        (r'print\("📸 \[PHOTO\] Starting photo transfer: ([^"]+)"\)', 
         r'let timer = Logger.performance("Photo Transfer: \1", category: .photoTransfer)\n        Logger.info(.photoTransfer, "Starting photo transfer: \1")'),
        
        (r'print\("❌ \[PHOTO\] Failed to compress photo"\)', 
         r'Logger.error(.photoTransfer, "Failed to compress photo")'),
        
        (r'print\("📸 \[PHOTO\] Compressed photo size: ([^"]+)"\)', 
         r'Logger.info(.photoTransfer, "Compressed photo: \1")'),
        
        (r'print\("📸 \[PHOTO\] Created metadata for file ([^"]+)"\)', 
         r'Logger.info(.photoTransfer, "Created metadata for file \1")'),
        
        (r'print\("📸 \[PHOTO\] Active transfers: ([^"]+)"\)', 
         r'Logger.debug(.photoTransfer, "Active transfers: \1")'),
        
        (r'print\("📸 \[PHOTO\] About to send metadata packet\.\.\."\)', 
         r'Logger.debug(.photoTransfer, "Sending metadata packet...")'),
        
        (r'print\("📸 \[PHOTO\] Created (\d+) chunks for file ([^"]+)"\)', 
         r'Logger.info(.photoTransfer, "Created \1 chunks for file \2")'),
        
        (r'print\("📸 \[PHOTO\] Chunk indices: ([^"]+)"\)', 
         r'Logger.debug(.photoTransfer, "Chunk indices: \1")'),
        
        (r'print\("📸 \[PHOTO\] Finished sending all chunks for file ([^"]+)"\)', 
         r'Logger.info(.photoTransfer, "Finished sending all chunks for file \1")\n        timer\.finish\(\)'),
        
        (r'print\("📸 \[PHOTO\] Transfer cancelled or completed for file ([^"]+)"\)', 
         r'Logger.info(.photoTransfer, "Transfer cancelled or completed for file \1")'),
        
        # Error handling
        (r'print\("❌ \[PHOTO\] Failed to encode chunk"\)', 
         r'Logger.error(.photoTransfer, "Failed to encode chunk")'),
        
        (r'print\("📸 \[PHOTO\] Chunk (\d+) payload size: (\d+) bytes"\)', 
         r'Logger.debug(.photoTransfer, "Chunk \1 payload size: \2 bytes")'),
        
        (r'print\("❌ \[PHOTO\] Chunk payload too large: (\d+) bytes \(max 65535\)"\)', 
         r'Logger.error(.photoTransfer, "Chunk payload too large: \1 bytes (max 65535)")'),
        
        (r'print\("📸 \[PHOTO\] Sending chunk (\d+) for photo ([^"]+)"\)', 
         r'Logger.debug(.photoTransfer, "Sending chunk \1 for photo \2")'),
        
        (r'print\("📸 \[PHOTO\] Broadcasting packet type ([^"]+)"\)', 
         r'Logger.debug(.photoTransfer, "Broadcasting packet type \1")'),
        
        (r'print\("📸 \[PHOTO\] About to call broadcastPacket for chunk (\d+)"\)', 
         r'Logger.debug(.photoTransfer, "About to call broadcastPacket for chunk \1")'),
        
        # Progress tracking
        (r'print\("📊 \[PHOTO\] Progress: (\d+)/(\d+) chunks received"\)', 
         r'Logger.info(.photoTransfer, "Progress: \1/\2 chunks received")'),
        
        (r'print\("🎉 \[PHOTO\] Photo transfer complete! Received (\d+)/(\d+) chunks"\)', 
         r'Logger.info(.photoTransfer, "Photo transfer complete! Received \1/\2 chunks")'),
        
        (r'print\("🎉 \[PHOTO\] Starting photo completion for ([^"]+)"\)', 
         r'Logger.info(.photoTransfer, "Starting photo completion for \1")'),
        
        (r'print\("✅ \[PHOTO\] Successfully saved photo: ([^"]+)"\)', 
         r'Logger.info(.photoTransfer, "Successfully saved photo: \1")'),
        
        (r'print\("❌ \[PHOTO\] Failed to save photo: ([^"]+)"\)', 
         r'Logger.error(.photoTransfer, "Failed to save photo: \1")'),
        
        (r'print\("📊 \[PHOTO\] Transfer progress: (\d+)%"\)', 
         r'Logger.info(.photoTransfer, "Transfer progress: \1%")'),
    ]
    
    # Apply replacements
    for pattern, replacement in replacements:
        content = re.sub(pattern, replacement, content)
    
    # Write back to file
    with open(file_path, 'w', encoding='utf-8') as f:
        f.write(content)
    
    print(f"Migrated {file_path}")

def migrate_file_transfer_service():
    """Migrate FileTransferService.swift print statements."""
    file_path = "bitchat/Services/FileTransferService.swift"
    
    if not os.path.exists(file_path):
        print(f"File not found: {file_path}")
        return
    
    backup_file(file_path)
    
    with open(file_path, 'r', encoding='utf-8') as f:
        content = f.read()
    
    # Migration patterns for FileTransferService
    replacements = [
        # Performance-critical operations
        (r'print\("🔵 \[FILE\] Starting file transfer: ([^"]+)"\)', 
         r'let timer = Logger.performance("File Transfer: \1", category: .fileTransfer)\n        Logger.info(.fileTransfer, "Starting file transfer: \1")'),
        
        (r'print\("❌ \[FILE\] Failed to read file: ([^"]+)"\)', 
         r'Logger.error(.fileTransfer, "Failed to read file: \1")'),
        
        (r'print\("❌ \[FILE\] Failed to encode chunk"\)', 
         r'Logger.error(.fileTransfer, "Failed to encode chunk")'),
        
        (r'print\("📁 \[FILE\] Chunk (\d+) payload size: (\d+) bytes"\)', 
         r'Logger.debug(.fileTransfer, "Chunk \1 payload size: \2 bytes")'),
        
        (r'print\("❌ \[FILE\] Chunk payload too large: (\d+) bytes \(max 65535\)"\)', 
         r'Logger.error(.fileTransfer, "Chunk payload too large: \1 bytes (max 65535)")'),
        
        (r'print\("🔵 \[FILE\] Sending chunk (\d+) for file ([^"]+)"\)', 
         r'Logger.debug(.fileTransfer, "Sending chunk \1 for file \2")'),
        
        (r'print\("📁 \[FILE\] Broadcasting packet type ([^"]+)"\)', 
         r'Logger.debug(.fileTransfer, "Broadcasting packet type \1")'),
        
        (r'print\("📁 \[FILE\] About to call broadcastPacket for chunk (\d+)"\)', 
         r'Logger.debug(.fileTransfer, "About to call broadcastPacket for chunk \1")'),
        
        # Progress tracking
        (r'print\("📁 \[FILE\] FileTransferService received chunk (\d+) from ([^"]+)"\)', 
         r'Logger.info(.fileTransfer, "FileTransferService received chunk \1 from \2")'),
        
        (r'print\("📁 \[FILE\] Processing chunk (\d+) for file ([^"]+)"\)', 
         r'Logger.info(.fileTransfer, "Processing chunk \1 for file \2")'),
        
        (r'print\("❌ \[FILE\] Received chunk without metadata for file: ([^"]+)"\)', 
         r'Logger.error(.fileTransfer, "Received chunk without metadata for file: \1")'),
        
        (r'print\("📁 \[FILE\] Found session for file ([^"]+), adding chunk (\d+)"\)', 
         r'Logger.info(.fileTransfer, "Found session for file \1, adding chunk \2")'),
        
        (r'print\("📊 \[FILE\] Progress: (\d+)/(\d+) chunks received"\)', 
         r'Logger.info(.fileTransfer, "Progress: \1/\2 chunks received")'),
        
        (r'print\("🎉 \[FILE\] Transfer complete! Received (\d+)/(\d+) chunks"\)', 
         r'Logger.info(.fileTransfer, "Transfer complete! Received \1/\2 chunks")\n        timer\.finish\(\)'),
        
        (r'print\("🎉 \[FILE\] Starting file completion for ([^"]+)"\)', 
         r'Logger.info(.fileTransfer, "Starting file completion for \1")'),
        
        (r'print\("❌ \[FILE\] Missing chunk (\d+) for file ([^"]+)"\)', 
         r'Logger.error(.fileTransfer, "Missing chunk \1 for file \2")'),
        
        (r'print\("❌ \[FILE\] Checksum mismatch for file ([^"]+)"\)', 
         r'Logger.error(.fileTransfer, "Checksum mismatch for file \1")'),
        
        (r'print\("✅ \[FILE\] Successfully saved file: ([^"]+)"\)', 
         r'Logger.info(.fileTransfer, "Successfully saved file: \1")'),
        
        (r'print\("🔵 \[FILE\] Starting file transfer: ([^"]+) \((\d+) bytes\)"\)', 
         r'Logger.info(.fileTransfer, "Starting file transfer: \1 (\2 bytes)")'),
        
        (r'print\("❌ \[FILE\] Bluetooth service is nil!"\)', 
         r'Logger.error(.fileTransfer, "Bluetooth service is nil!")'),
        
        (r'print\("🔵 \[FILE\] Broadcasting file transfer start packet"\)', 
         r'Logger.info(.fileTransfer, "Broadcasting file transfer start packet")'),
        
        (r'print\("❌ \[FILE\] Failed to encode file transfer start message"\)', 
         r'Logger.error(.fileTransfer, "Failed to encode file transfer start message")'),
    ]
    
    # Apply replacements
    for pattern, replacement in replacements:
        content = re.sub(pattern, replacement, content)
    
    # Write back to file
    with open(file_path, 'w', encoding='utf-8') as f:
        f.write(content)
    
    print(f"Migrated {file_path}")

def main():
    print("Quick Migration Script for Critical Print Statements")
    print("=" * 55)
    print()
    
    print("This script will migrate the most critical print statements")
    print("to the new logging system for better performance debugging.")
    print()
    
    response = input("Do you want to proceed? (y/N): ")
    if response.lower() != 'y':
        print("Migration cancelled.")
        return
    
    print()
    print("Starting migration...")
    print()
    
    # Migrate critical services
    migrate_photo_transfer_service()
    migrate_file_transfer_service()
    
    print()
    print("Migration completed!")
    print()
    print("Next steps:")
    print("1. Build and test the application")
    print("2. Use the DebugView (double-tap app title) to configure logging")
    print("3. Test photo and file transfers to see the new logging in action")
    print("4. Monitor performance metrics in the DebugView")
    print()
    print("Note: Backup files have been created with .backup extension")

if __name__ == "__main__":
    main()
