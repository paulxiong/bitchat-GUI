#!/usr/bin/env python3
"""
Add Logger.swift and DebugView.swift to Xcode project
"""

import re
import uuid

def generate_uuid():
    """Generate a UUID for Xcode project files."""
    return str(uuid.uuid4()).upper().replace('-', '')

def add_files_to_project():
    """Add Logger.swift and DebugView.swift to the Xcode project."""
    
    project_file = "bitchat.xcodeproj/project.pbxproj"
    
    # Read the project file
    with open(project_file, 'r') as f:
        content = f.read()
    
    # Generate UUIDs for the new files
    logger_uuid = generate_uuid()
    debugview_uuid = generate_uuid()
    
    # Add file references to PBXFileReference section
    file_ref_pattern = r'(/\* End PBXFileReference section \*/)'
    file_ref_addition = f'''		{logger_uuid} /* Logger.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = Logger.swift; sourceTree = "<group>"; }};
		{debugview_uuid} /* DebugView.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = DebugView.swift; sourceTree = "<group>"; }};
/* End PBXFileReference section */'''
    
    content = re.sub(file_ref_pattern, file_ref_addition, content)
    
    # Add Logger.swift to Utils group
    utils_pattern = r'(9A78348821A7D3374607D4E3 /\* Utils \*/ = \{\s*isa = PBXGroup;\s*children = \([^)]+\);)'
    utils_replacement = r'\1\n				' + logger_uuid + ' /* Logger.swift */,'
    content = re.sub(utils_pattern, utils_replacement, content)
    
    # Add DebugView.swift to Views group
    views_pattern = r'(A55126E93155456CAA8D6656 /\* Views \*/ = \{\s*isa = PBXGroup;\s*children = \([^)]+\);)'
    views_replacement = r'\1\n				' + debugview_uuid + ' /* DebugView.swift */,'
    content = re.sub(views_pattern, views_replacement, content)
    
    # Add build file references
    build_file_pattern = r'(/\* End PBXBuildFile section \*/)'
    build_file_addition = f'''		{logger_uuid[:8]} /* Logger.swift in Sources */ = {{isa = PBXBuildFile; fileRef = {logger_uuid} /* Logger.swift */; }};
		{debugview_uuid[:8]} /* DebugView.swift in Sources */ = {{isa = PBXBuildFile; fileRef = {debugview_uuid} /* DebugView.swift */; }};
/* End PBXBuildFile section */'''
    
    content = re.sub(build_file_pattern, build_file_addition, content)
    
    # Add to Sources build phase for both iOS and macOS targets
    # Find the Sources build phases and add the files
    sources_pattern = r'(files = \([^)]*\);[\s]*name = Sources;)'
    sources_replacement = r'\1\n				' + logger_uuid[:8] + ' /* Logger.swift in Sources */,\n				' + debugview_uuid[:8] + ' /* DebugView.swift in Sources */,'
    content = re.sub(sources_pattern, sources_replacement, content)
    
    # Write back to file
    with open(project_file, 'w') as f:
        f.write(content)
    
    print(f"Added Logger.swift (UUID: {logger_uuid}) to Utils group")
    print(f"Added DebugView.swift (UUID: {debugview_uuid}) to Views group")
    print("Files have been added to the Xcode project")

if __name__ == "__main__":
    add_files_to_project()
