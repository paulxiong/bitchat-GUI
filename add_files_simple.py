#!/usr/bin/env python3
"""
Simple script to add Logger.swift and DebugView.swift to Xcode project
"""

import subprocess
import os

def add_files_to_project():
    """Add the new files to the Xcode project using xcodebuild."""
    
    # Check if files exist
    logger_file = "bitchat/Utils/Logger.swift"
    debugview_file = "bitchat/Views/DebugView.swift"
    
    if not os.path.exists(logger_file):
        print(f"Error: {logger_file} not found")
        return False
        
    if not os.path.exists(debugview_file):
        print(f"Error: {debugview_file} not found")
        return False
    
    print("Files found. Now you need to manually add them to Xcode:")
    print()
    print("1. Open bitchat.xcodeproj in Xcode")
    print("2. Right-click on the 'Utils' folder in the project navigator")
    print("3. Select 'Add Files to bitchat'")
    print("4. Navigate to and select 'bitchat/Utils/Logger.swift'")
    print("5. Make sure 'Add to target: bitchat_iOS' is checked")
    print("6. Click 'Add'")
    print()
    print("7. Right-click on the 'Views' folder in the project navigator")
    print("8. Select 'Add Files to bitchat'")
    print("9. Navigate to and select 'bitchat/Views/DebugView.swift'")
    print("10. Make sure 'Add to target: bitchat_iOS' is checked")
    print("11. Click 'Add'")
    print()
    print("After adding the files, you can build and test the debug interface.")
    
    return True

if __name__ == "__main__":
    add_files_to_project()
