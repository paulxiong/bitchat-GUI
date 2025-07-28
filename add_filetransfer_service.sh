#!/bin/bash

# Script to add FileTransferService.swift to the Xcode project
# Run this script from the project root directory

echo "Adding FileTransferService.swift to Xcode project..."

# Check if the file exists
if [ ! -f "bitchat/Services/FileTransferService.swift" ]; then
    echo "❌ Error: FileTransferService.swift not found in bitchat/Services/"
    exit 1
fi

echo "✅ FileTransferService.swift found"
echo ""
echo "📋 Manual steps required:"
echo "1. Open bitchat.xcodeproj in Xcode"
echo "2. Right-click on the 'Services' group in the project navigator"
echo "3. Select 'Add Files to \"bitchat\"'"
echo "4. Navigate to and select: bitchat/Services/FileTransferService.swift"
echo "5. Make sure 'Add to target: bitchat_iOS' is checked"
echo "6. Click 'Add'"
echo ""
echo "🔧 After adding the file, you may need to:"
echo "- Clean the build folder \(Product > Clean Build Folder\)"
echo "- Build the project to check for any compilation errors"
echo ""
echo "📁 The file has been created at: bitchat/Services/FileTransferService.swift" 