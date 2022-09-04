import os
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import List, Dict, Set

def print_help():
    print("""Usage: sort_project_items.py [<project file>] [/r] [/x]
       Sorts the ItemGroup contents of an MSBuild project file alphabetically.
       If the project file is not specified sorts all files in the current
       directory.
       If /x is specified, omits XML declaration

sort_project_items.py /r
       Recursively sorts all *.csproj && *.vbproj files in the current directory and all
       subdirectories (XML declaration included in result.)

sort_project_items.py /x
       Sorts all *.csproj && *.vbproj files in the current directory (XML declaration omitted in result.)""")

def sort_project_items(file_path: str, omit_xml_declaration: bool):
    tree = ET.parse(file_path)
    root = tree.getroot()
    msbuild_namespace = root.tag.split('}')[0] + '}'
    item_group_name = f"{msbuild_namespace}ItemGroup"

    item_groups = root.findall(item_group_name)
    processed_item_groups = []

    combine_compatible_item_groups(item_groups, processed_item_groups)

    for item_group in processed_item_groups:
        sort_item_group(item_group)

    original_bytes = Path(file_path).read_bytes()
    new_bytes = ET.tostring(root, encoding='utf-8', xml_declaration=not omit_xml_declaration)

    if original_bytes != new_bytes:
        print(f"Changed: {file_path}")
        Path(file_path).write_bytes(new_bytes)

    for item_group in processed_item_groups:
        for item in item_group:
            include = item.attrib.get("Include")
            if include:
                path = Path(file_path).parent / include
                if path.suffix.lower() == ".licx":
                    sort_license_file(path)
                elif path.name.lower() == "packages.config":
                    sort_package_config_file(path)

def combine_compatible_item_groups(item_groups: List[ET.Element], processed_item_groups: List[ET.Element]):
    item_type_lookup = {i: get_item_types_from_item_group(i) for i in item_groups}
    for item_group in item_groups:
        if not list(item_group):
            item_group.clear()
            continue

        suitable_existing_item_group = find_suitable_item_group(processed_item_groups, item_group, item_type_lookup)
        if suitable_existing_item_group:
            replant_all_items(item_group, suitable_existing_item_group)
            item_group.clear()
        else:
            processed_item_groups.append(item_group)

def get_item_types_from_item_group(item_group: ET.Element) -> Set[str]:
    return {item.tag.split('}')[1] for item in item_group}

def find_suitable_item_group(existing_item_groups: List[ET.Element], item_group: ET.Element, item_type_lookup: Dict[ET.Element, Set[str]]):
    for existing in existing_item_groups:
        item_types_in_existing = item_type_lookup[existing]
        item_types_in_current = item_type_lookup[item_group]
        if item_types_in_current.issubset(item_types_in_existing) and are_item_groups_mergeable(item_group, existing):
            return existing
    return None

def are_item_groups_mergeable(left: ET.Element, right: ET.Element) -> bool:
    return attribute_missing_or_same(left, right, "Label") and attribute_missing_or_same(left, right, "Condition")

def attribute_missing_or_same(left: ET.Element, right: ET.Element, attribute_name: str) -> bool:
    left_attr = left.attrib.get(attribute_name)
    right_attr = right.attrib.get(attribute_name)
    return (left_attr is None and right_attr is None) or (left_attr == right_attr)

def sort_item_group(item_group: ET.Element):
    original = list(item_group)
    sorted_items = sorted(original, key=lambda i: (i.tag.split('}')[1], i.attrib.get("Include", "")))
    item_group[:] = sorted_items

def sort_license_file(file: Path):
    text = file.read_text()
    if not text:
        return

    split = text.splitlines()
    split.sort(key=str.casefold)

    new_text = "\n".join(split)
    if text != new_text:
        print(f"Changed: {file}")
        file.write_text(new_text)

def sort_package_config_file(file: Path):
    tree = ET.parse(file)
    root = tree.getroot()
    msbuild_namespace = root.tag.split('}')[0] + '}'
    package_name = f"{msbuild_namespace}package"
    packages = root.findall(package_name)

    original = list(packages)
    sorted_packages = sorted(original, key=lambda i: i.attrib.get("id", ""))
    
    changed = False
    for original_package, sorted_package in zip(original, sorted_packages):
        if original_package != sorted_package:
            original_package.clear()
            original_package.tag = sorted_package.tag
            original_package.attrib = sorted_package.attrib
            changed = True

    if changed:
        print(f"Changed: {file}")
        tree.write(file, xml_declaration=True, encoding='utf-8')

if __name__ == "__main__":
    omit_xml_declaration = False
    args = set(sys.argv[1:])

    if "/x" in args or "-x" in args:
        args.discard("/x")
        args.discard("-x")
        omit_xml_declaration = True

    if len(args) > 1:
        print_help()
        sys.exit(-1)

    if any(a in args for a in ["/?", "-h", "help"]):
        print_help()
        sys.exit(0)

    if not args or (len(args) == 1 and (args.pop() in ["/r", "-r"])):
        search_option = os.walk(os.getcwd())
        for root, _, files in search_option:
            for file in files:
                if file.endswith(('.csproj', '.vbproj')):
                    sort_project_items(os.path.join(root, file), omit_xml_declaration)
    else:
        file_path = args.pop()
        if os.path.exists(file_path):
            sort_project_items(file_path, omit_xml_declaration)
        else:
            print(f"File not found: {file_path}")
            sys.exit(-1)

    sys.exit(0)