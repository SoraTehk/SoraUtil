import os
from pathlib import Path

# Current directory
rootPath = Path.cwd()
# Exclude list

allCount = 0
skipCount = 0
processedCount = 0
for subDir, dirs, files in os.walk(rootPath):
    for fileFullName in files:
        allCount += 1
        filePath = os.path.join(subDir, fileFullName)
        fileName, fileExt = os.path.splitext(fileFullName)
        fileExt = fileExt.lower()

        if fileExt != ".meta":
            continue

        os.remove(filePath)
        print("Removed: " + filePath)