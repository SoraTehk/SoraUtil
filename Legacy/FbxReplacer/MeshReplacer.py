import bpy
import os

def cleanup_scene():
    bpy.ops.object.delete({"selected_objects": bpy.context.scene.objects})
    bpy.ops.wm.read_factory_settings(use_empty=True)

allCount = 0
skipCount = 0
errorCount = 0
processedCount = 0
for subDir, dirs, files in os.walk('.'):
    for file_full_name in files:
        allCount += 1
        file_path = os.path.join(subDir, file_full_name)
        file_name, file_ext = os.path.splitext(file_full_name)
        file_ext = file_ext.lower()
        
        if file_ext != '.fbx' or "Effects" in file_path:
            skipCount += 1
            continue
        
        cleanup_scene()
        
        try:
            bpy.ops.import_scene.fbx(filepath=file_path)
        except:
            errorCount += 1
        else:
            for obj in bpy.data.objects:
                if obj.type != 'MESH':
                    continue
                
                # Creating empty mesh
                vertices = [(0, 0, 0),]
                edges = []
                faces = []
                empty_mesh = bpy.data.meshes.new('Empty')
                empty_mesh.from_pydata(vertices, edges, faces)
                empty_mesh.update()
                
                # Replace obj mesh with empty mesh
                obj.data = empty_mesh
                
                bpy.ops.export_scene.fbx(filepath=file_path)
                processedCount +=1
                print("Processed: " + file_path)
        
print("Scanned: " + str(allCount) + ", Skipped:" + str(skipCount) + ", Error:" + str(errorCount) + ", Processed:" + str(processedCount))