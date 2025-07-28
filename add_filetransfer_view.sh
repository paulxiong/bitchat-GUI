#!/bin/bash

# Script to add FileTransferView.swift to the Xcode project
# Run this script from the project root directory

echo "Adding FileTransferView.swift to Xcode project..."

# Check if the file exists
if [ ! -f "bitchat/Views/FileTransferView.swift" ]; then
    echo "❌ Error: FileTransferView.swift not found in bitchat/Views/"
    exit 1
fi

echo "✅ FileTransferView.swift found"
echo ""
echo "📋 Manual steps required:"
echo "1. Open bitchat.xcodeproj in Xcode"
echo "2. Right-click on the 'Views' group in the project navigator"
echo "3. Select 'Add Files to \"bitchat\"'"
echo "4. Navigate to and select: bitchat/Views/FileTransferView.swift"
echo "5. Make sure 'Add to target: bitchat_iOS' is checked"
echo "6. Click 'Add'"
echo ""
echo "🔧 After adding the file, you may need to:"
echo "- Clean the build folder \(Product > Clean Build Folder\)"
echo "- Build the project to check for any compilation errors"
echo ""
echo "📁 The file has been created at: bitchat/Views/FileTransferView.swift" 