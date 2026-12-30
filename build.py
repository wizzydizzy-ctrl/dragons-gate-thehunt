#!/usr/bin/env python3
"""Build independently installable Mudlet releases."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import xml.etree.ElementTree as ET
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

HERE = Path(__file__).resolve().parent
OWNER = "wizzydizzy-ctrl"
PACKAGES = {
    "TheHunt": ("dragons-gate-thehunt", "OldCemeteryHunt.lua", "thehunt|cemhunt",
        "Hunt supported Dragon's Gate monsters with class-based recovery, looting, group support, and optional walking."),
    "GrindShield": ("dragons-gate-grindshield", "GrindShield.lua", "grindshield",
        "Train Shield Use and recovery while the script monitors your health, fatigue, room, and equipment."),
    "GrindTurning": ("dragons-gate-grindturning", "OldCemeteryHunt.lua", "grindturning",
        "Practice Turn Undead as a Cleric, with optional attacks, corpse stripping, and loot pickup."),
}
TABLES = ["DragonGateSpellCatalog", "DragonGateMonsterCatalog", "DragonGateObjectCatalog"]
SHARED_SOURCES = ("DragonGateCombatProfiles.lua", "DragonGateGearReplacement.lua")


def source_path(name):
    exported = HERE / "src" / name
    return exported if exported.is_file() else HERE.parent / name


def lua_function(path):
    return "function(...)\n" + path.read_text(encoding="utf-8") + "\nend"


def lua_data(path):
    return "(" + lua_function(path) + ")()"


def write_member(archive, name, contents):
    member = ZipInfo(name, (2020, 1, 1, 0, 0, 0))
    member.compress_type = ZIP_DEFLATED
    member.external_attr = 0o644 << 16
    archive.writestr(member, contents)


def write_package(path, xml, metadata):
    name = path.stem
    with ZipFile(path, "w") as archive:
        write_member(archive, f"{name}.xml", ET.tostring(xml, encoding="utf-8", xml_declaration=True))
        write_member(archive, "config.lua", metadata)
        write_member(archive, "NOTICE.txt", (HERE / "NOTICE.txt").read_text(encoding="utf-8"))


def add_script(root, name, contents):
    script = ET.SubElement(ET.SubElement(root, "ScriptPackage"), "Script", isActive="yes", isFolder="no")
    ET.SubElement(script, "name").text = name
    ET.SubElement(script, "script").text = contents


def build_installer(name, output):
    repo = PACKAGES[name][0]
    installer = name + "Installer"
    config = f'{{name = "{name}", repository = "{repo}"}}'
    functions = ",\n".join(lua_function(HERE / path) for path in ("updater.lua", "sha256.lua"))
    script = (
        f"local install = {lua_function(HERE / 'installer.lua')}\n"
        "tempTimer(0.25, function()\n"
        f'    local removed, reason = uninstallPackage("{installer}")\n'
        f'    if not removed then echo("\\n[{name}] " .. tostring(reason) .. "\\n"); return end\n'
        f"    install({config}, {functions})\n"
        "end)\n"
    )
    root = ET.Element("MudletPackage", version="1.001")
    add_script(root, installer, script)
    write_package(output / (installer + ".mpackage"), root, f'mpackage = "{installer}"\n')


def build(name, version, output, local_data=False):
    if not re.fullmatch(r"\d{1,6}\.\d{1,6}\.\d{1,6}", version):
        raise ValueError("Use a version such as 0.1.0.")
    repo, engine, aliases, _ = PACKAGES[name]
    asset = f"{name}.mpackage"
    prefix = f"https://github.com/{OWNER}/{repo}/releases/"
    output.mkdir(parents=True, exist_ok=True)
    catalogs = HERE.parent if local_data else HERE / "data"
    tables = TABLES + (["DragonGateLootValues"] if name in ("TheHunt", "GrindTurning") else [])
    data = [f"    {key} = {lua_data(catalogs / (key + '.lua'))}," for key in tables]
    data.extend(f"    {Path(filename).stem} = {lua_data(source_path(filename))}," for filename in SHARED_SOURCES)
    if name in ("TheHunt", "GrindTurning"):
        shared_catalog = HERE / "data" / "DragonGateLootWords.lua"
        data.append("    DragonGateLootWords = " + lua_function(shared_catalog) + ",")
        data.append("    DragonGateItemSelectors = " + lua_data(HERE / "data" / "DragonGateItemSelectors.lua") + ",")
    config = ", ".join(f"{key} = {json.dumps(value)}" for key, value in {
        "name": name, "version": version, "repository": repo,
    }.items())
    if local_data:
        config += ", localData = true"
    initializer = f"local start = {lua_function(HERE / 'package.lua')}\n"
    initializer += f"start({{{config}}}, {{\n" + "\n".join(data) + "\n}, "
    initializer += ",\n".join(lua_function(path) for path in (
        source_path(engine), HERE / "updater.lua", HERE / "sha256.lua", HERE / "StatusBox.lua", HERE / "CombatStance.lua", HERE / "CommandAbbreviations.lua",
        HERE / "CoreClient.lua", HERE / "GameData.lua",
    )) + ")\n"
    if not local_data and ("/Users/" in initializer or "docs.google.com/spreadsheets" in initializer):
        raise ValueError("The release contains a local path or a nonpublic source link.")

    root = ET.Element("MudletPackage", version="1.001")
    alias = ET.SubElement(ET.SubElement(root, "AliasPackage"), "Alias", isActive="yes", isFolder="no")
    ET.SubElement(alias, "name").text = f"{name} Commands"
    ET.SubElement(alias, "script").text = (
        f'local kit = DGCombatPackages and DGCombatPackages.entries["{name}"]\n'
        f'if kit then kit.run(matches[3], matches[2]:lower()) else echo("\\n[{name}] Package failed to load.\\n") end'
    )
    ET.SubElement(alias, "regex").text = rf"(?i)^({aliases})(?:[ \t]+(.*))?$"
    add_script(root, f"{name} Runtime", initializer)
    metadata = f'mpackage = "{name}"\ntitle = "{name}"\nversion = "{version}"\n'
    write_package(output / asset, root, metadata)
    if not local_data:
        build_installer(name, output)
    payload = (output / asset).read_bytes()
    manifest = {
        "package": name, "version": version, "minimum_mudlet": "5.0.0",
        "archive_url": f"{prefix}download/v{version}/{asset}", "archive_size": len(payload),
        "sha256": hashlib.sha256(payload).hexdigest(),
    }
    (output / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return output / asset


def export(name, destination):
    repo, engine, _, description = PACKAGES[name]
    destination.mkdir(parents=True, exist_ok=True)
    for path in ("build.py", "package.lua", "installer.lua", "updater.lua", "sha256.lua", "StatusBox.lua", "CombatStance.lua", "CommandAbbreviations.lua", "CoreClient.lua", "GameData.lua", "NOTICE.txt"):
        shutil.copy2(HERE / path, destination / path)
    shutil.copytree(HERE / "data", destination / "data", dirs_exist_ok=True)
    (destination / "src").mkdir(exist_ok=True)
    for path in (engine, *SHARED_SOURCES):
        shutil.copy2(source_path(path), destination / "src" / path)
    instructions = (HERE / "README.template.md").read_text(encoding="utf-8")
    requirements, behavior = (HERE / "docs" / (name + ".md")).read_text(encoding="utf-8").split("\n## What it does\n", 1)
    for token, value in {
        "NAME": name, "COMMAND": name.lower(), "REPO": repo, "DESCRIPTION": description,
        "REQUIREMENTS": requirements.rstrip(), "BEHAVIOR": "## What it does\n" + behavior.rstrip(),
    }.items():
        instructions = instructions.replace("@" + token + "@", value)
    (destination / "README.md").write_text(instructions, encoding="utf-8")
    (destination / ".gitignore").write_text("dist/\n__pycache__/\n.DS_Store\n", encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    choices = PACKAGES
    if (HERE / "src").is_dir():
        choices = [name for name, (_, engine, _, _) in PACKAGES.items() if (HERE / "src" / engine).is_file()]
    parser.add_argument("name", choices=choices)
    parser.add_argument("version")
    parser.add_argument("--output", type=Path)
    parser.add_argument("--export", type=Path)
    parser.add_argument("--local-data", action="store_true", help="Personal testing with development catalogs.")
    args = parser.parse_args()
    if args.local_data and args.export:
        parser.error("Development catalogs are for local builds.")
    if args.export:
        export(args.name, args.export)
    variant = "local" if args.local_data else "public"
    print(build(args.name, args.version, args.output or HERE / "dist" / variant / args.name, args.local_data))


if __name__ == "__main__":
    main()
