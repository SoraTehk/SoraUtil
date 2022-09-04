import configparser
import os
import shutil
import png
from pathlib import Path
from PIL import Image

# Working directory
rootPath = Path.cwd()

# Parsing configuration file
config = configparser.ConfigParser()
config.read(os.path.join(rootPath, "Replacer.conf"))
# Settings section
setting_config = config["Settings"]
template_prefab_path = setting_config["prefab_path"] = setting_config.get("prefab_path", "./Cube.prefab")
# Filter section
filter_config = config["Filter"]
excluded_list = filter_config["excluded_files"] = config.items("excluded_files")

allCount = 0
skipCount = 0
processedCount = 0
for subDir, dirs, files in os.walk(rootPath):
    for file_full_name in files:
        allCount += 1
        file_path = os.path.join(subDir, file_full_name)
        file_name, file_ext = os.path.splitext(file_full_name)
        file_ext = file_ext.lower()

        if os.path.normpath(template_prefab_path) == os.path.normpath(file_path):
            skipCount += 1
            continue
        
        for excluded_file in excluded_list:
            if os.path.normpath(file_path) == os.path.normpath(excluded_file):
                skipCount +=1
                continue

        if file_ext == ".prefab":
            processedCount += 1
            print("Processing: " + file_path)

            shutil.copyfile(template_prefab_path, file_path)
        elif file_ext == ".png":
            processedCount += 1
            print("Processing: " + file_path)

            img = Image.open(file_path)
            imgRows = []
            for y in range(img.height):
                row = ()
                for x in range(img.width):
                    row = row + (0, 0, 0, 0)
                
                imgRows.append(row)

            file = open(file_path, 'wb')
            pngWriter = png.Writer(img.width, img.height, greyscale=False, alpha=True)
            pngWriter.write(file, imgRows)
            file.close()

print("Scanned: " + str(allCount) + ", Skipped:" + str(skipCount) + ", Processed:" + str(processedCount))