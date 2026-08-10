#!/usr/bin/env python3
"""Generate App/SnoregaNidra.xcodeproj without xcodegen.

xcodegen is a macOS-only Swift binary, which makes `App/project.yml`
unusable from a Linux checkout (or any machine that only has a remote
xcodebuild). This script emits an equivalent project — same targets,
settings, local Swift package dependency and shared scheme — so the app
can be built anywhere.

    python3 scripts/gen-xcodeproj.py

Settings here mirror App/project.yml; change both together.
"""

from __future__ import annotations

import hashlib
import os
import shutil
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP_DIR = REPO / "App"
PROJECT = APP_DIR / "SnoregaNidra.xcodeproj"

APP_TARGET = "SnoregaNidra"
UITEST_TARGET = "SnoregaNidraUITests"
BUNDLE_ID = "com.henghonglee.snorega-nidra"
DEPLOYMENT_TARGET = "17.0"
SWIFT_VERSION = "6.0"
PACKAGE_PRODUCT = "SnoregaNidraKit"


def oid(*parts: str) -> str:
    """Stable 24-hex-char object id, so regenerating gives no diff churn."""
    digest = hashlib.md5("/".join(parts).encode()).hexdigest()
    return digest[:24].upper()


def quote(value: str) -> str:
    """Quote a pbxproj value when it is not a bare identifier."""
    if value and all(c.isalnum() or c in "_./" for c in value) and not value.startswith("."):
        return value
    return '"%s"' % value.replace("\\", "\\\\").replace('"', '\\"')


def swift_sources(root: Path) -> list[str]:
    """Target-relative paths of every Swift file under a target directory."""
    return sorted(
        str(p.relative_to(root)) for p in root.rglob("*.swift")
    )


def settings_block(settings: dict[str, object], indent: str) -> str:
    lines = []
    for key in sorted(settings):
        value = settings[key]
        if isinstance(value, list):
            rendered = "(\n" + "".join(
                f"{indent}\t\t{quote(str(v))},\n" for v in value
            ) + f"{indent}\t)"
        else:
            rendered = quote(str(value))
        lines.append(f"{indent}\t{key} = {rendered};")
    return "\n".join(lines)


class Group:
    """A PBXGroup mirroring one source directory."""

    def __init__(self, name: str, path: str | None, gid: str):
        self.name = name
        self.path = path
        self.gid = gid
        self.children: list[tuple[str, str]] = []  # (object id, comment)


def build_group_tree(target_name: str, root: Path, file_refs: dict[str, str]) -> tuple[Group, list[Group]]:
    """Build the group hierarchy for a target, creating file refs as we go."""
    groups: dict[str, Group] = {}
    root_group = Group(target_name, target_name, oid("group", target_name))
    groups[""] = root_group
    ordered = [root_group]

    def group_for(rel_dir: str) -> Group:
        if rel_dir in groups:
            return groups[rel_dir]
        parent = group_for(str(Path(rel_dir).parent)) if Path(rel_dir).parent != Path(".") else root_group
        name = Path(rel_dir).name
        group = Group(name, name, oid("group", target_name, rel_dir))
        groups[rel_dir] = group
        ordered.append(group)
        parent.children.append((group.gid, name))
        return group

    for rel in sorted(p.relative_to(root) for p in root.rglob("*") if p.is_file() and p.suffix in {".swift", ".plist", ".entitlements"}):
        rel_dir = str(rel.parent) if str(rel.parent) != "." else ""
        group = group_for(rel_dir) if rel_dir else root_group
        ref = oid("fileref", target_name, str(rel))
        file_refs[f"{target_name}/{rel}"] = ref
        group.children.append((ref, rel.name))

    return root_group, ordered


def file_type(name: str) -> str:
    if name.endswith(".swift"):
        return "sourcecode.swift"
    if name.endswith(".plist"):
        return "text.plist.xml"
    if name.endswith(".entitlements"):
        return "text.plist.entitlements"
    return "text"


def generate() -> str:
    file_refs: dict[str, str] = {}
    app_group, app_groups = build_group_tree(APP_TARGET, APP_DIR / APP_TARGET, file_refs)
    ui_group, ui_groups = build_group_tree(UITEST_TARGET, APP_DIR / UITEST_TARGET, file_refs)

    app_sources = swift_sources(APP_DIR / APP_TARGET)
    ui_sources = swift_sources(APP_DIR / UITEST_TARGET)

    ids = {
        "project": oid("project"),
        "main_group": oid("maingroup"),
        "products_group": oid("productsgroup"),
        "app_target": oid("target", APP_TARGET),
        "ui_target": oid("target", UITEST_TARGET),
        "app_product": oid("product", APP_TARGET),
        "ui_product": oid("product", UITEST_TARGET),
        "app_sources_phase": oid("sources", APP_TARGET),
        "app_frameworks_phase": oid("frameworks", APP_TARGET),
        "app_resources_phase": oid("resources", APP_TARGET),
        "ui_sources_phase": oid("sources", UITEST_TARGET),
        "ui_resources_phase": oid("resources", UITEST_TARGET),
        "project_cfg_list": oid("cfglist", "project"),
        "app_cfg_list": oid("cfglist", APP_TARGET),
        "ui_cfg_list": oid("cfglist", UITEST_TARGET),
        "local_package": oid("localpackage"),
        "package_product": oid("packageproduct"),
        "package_build_file": oid("buildfile", "package"),
        "ui_dependency": oid("dependency", UITEST_TARGET),
        "ui_proxy": oid("proxy", UITEST_TARGET),
    }
    for name in ("Debug", "Release"):
        ids[f"project_cfg_{name}"] = oid("cfg", "project", name)
        ids[f"app_cfg_{name}"] = oid("cfg", APP_TARGET, name)
        ids[f"ui_cfg_{name}"] = oid("cfg", UITEST_TARGET, name)

    out: list[str] = []
    w = out.append

    w("// !$*UTF8*$!")
    w("{")
    w("\tarchiveVersion = 1;")
    w("\tclasses = {")
    w("\t};")
    w("\tobjectVersion = 56;")
    w("\tobjects = {")

    # ---- PBXBuildFile ----
    w("\n/* Begin PBXBuildFile section */")
    for target, sources in ((APP_TARGET, app_sources), (UITEST_TARGET, ui_sources)):
        for rel in sources:
            bid = oid("buildfile", target, rel)
            ref = file_refs[f"{target}/{rel}"]
            w(f"\t\t{bid} /* {Path(rel).name} in Sources */ = {{isa = PBXBuildFile; fileRef = {ref}; }};")
    w(
        f"\t\t{ids['package_build_file']} /* {PACKAGE_PRODUCT} in Frameworks */ = "
        f"{{isa = PBXBuildFile; productRef = {ids['package_product']}; }};"
    )
    w("/* End PBXBuildFile section */")

    # ---- PBXContainerItemProxy ----
    w("\n/* Begin PBXContainerItemProxy section */")
    w(f"\t\t{ids['ui_proxy']} /* PBXContainerItemProxy */ = {{")
    w("\t\t\tisa = PBXContainerItemProxy;")
    w(f"\t\t\tcontainerPortal = {ids['project']} /* Project object */;")
    w("\t\t\tproxyType = 1;")
    w(f"\t\t\tremoteGlobalIDString = {ids['app_target']};")
    w(f"\t\t\tremoteInfo = {APP_TARGET};")
    w("\t\t};")
    w("/* End PBXContainerItemProxy section */")

    # ---- PBXFileReference ----
    w("\n/* Begin PBXFileReference section */")
    for key in sorted(file_refs):
        name = Path(key).name
        w(
            f"\t\t{file_refs[key]} /* {name} */ = {{isa = PBXFileReference; "
            f"lastKnownFileType = {file_type(name)}; path = {quote(name)}; sourceTree = \"<group>\"; }};"
        )
    w(
        f"\t\t{ids['app_product']} /* {APP_TARGET}.app */ = {{isa = PBXFileReference; "
        f"explicitFileType = wrapper.application; includeInIndex = 0; "
        f"path = {APP_TARGET}.app; sourceTree = BUILT_PRODUCTS_DIR; }};"
    )
    w(
        f"\t\t{ids['ui_product']} /* {UITEST_TARGET}.xctest */ = {{isa = PBXFileReference; "
        f"explicitFileType = wrapper.cfbundle; includeInIndex = 0; "
        f"path = {UITEST_TARGET}.xctest; sourceTree = BUILT_PRODUCTS_DIR; }};"
    )
    w("/* End PBXFileReference section */")

    # ---- PBXFrameworksBuildPhase ----
    w("\n/* Begin PBXFrameworksBuildPhase section */")
    w(f"\t\t{ids['app_frameworks_phase']} /* Frameworks */ = {{")
    w("\t\t\tisa = PBXFrameworksBuildPhase;")
    w("\t\t\tbuildActionMask = 2147483647;")
    w("\t\t\tfiles = (")
    w(f"\t\t\t\t{ids['package_build_file']} /* {PACKAGE_PRODUCT} in Frameworks */,")
    w("\t\t\t);")
    w("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    w("\t\t};")
    w("/* End PBXFrameworksBuildPhase section */")

    # ---- PBXGroup ----
    w("\n/* Begin PBXGroup section */")
    w(f"\t\t{ids['main_group']} = {{")
    w("\t\t\tisa = PBXGroup;")
    w("\t\t\tchildren = (")
    w(f"\t\t\t\t{app_group.gid} /* {APP_TARGET} */,")
    w(f"\t\t\t\t{ui_group.gid} /* {UITEST_TARGET} */,")
    w(f"\t\t\t\t{ids['products_group']} /* Products */,")
    w("\t\t\t);")
    w("\t\t\tsourceTree = \"<group>\";")
    w("\t\t};")
    w(f"\t\t{ids['products_group']} /* Products */ = {{")
    w("\t\t\tisa = PBXGroup;")
    w("\t\t\tchildren = (")
    w(f"\t\t\t\t{ids['app_product']} /* {APP_TARGET}.app */,")
    w(f"\t\t\t\t{ids['ui_product']} /* {UITEST_TARGET}.xctest */,")
    w("\t\t\t);")
    w("\t\t\tname = Products;")
    w("\t\t\tsourceTree = \"<group>\";")
    w("\t\t};")
    for group in app_groups + ui_groups:
        w(f"\t\t{group.gid} /* {group.name} */ = {{")
        w("\t\t\tisa = PBXGroup;")
        w("\t\t\tchildren = (")
        for child_id, comment in group.children:
            w(f"\t\t\t\t{child_id} /* {comment} */,")
        w("\t\t\t);")
        w(f"\t\t\tpath = {quote(group.path)};")
        w("\t\t\tsourceTree = \"<group>\";")
        w("\t\t};")
    w("/* End PBXGroup section */")

    # ---- PBXNativeTarget ----
    w("\n/* Begin PBXNativeTarget section */")
    w(f"\t\t{ids['app_target']} /* {APP_TARGET} */ = {{")
    w("\t\t\tisa = PBXNativeTarget;")
    w(f"\t\t\tbuildConfigurationList = {ids['app_cfg_list']};")
    w("\t\t\tbuildPhases = (")
    w(f"\t\t\t\t{ids['app_sources_phase']} /* Sources */,")
    w(f"\t\t\t\t{ids['app_frameworks_phase']} /* Frameworks */,")
    w(f"\t\t\t\t{ids['app_resources_phase']} /* Resources */,")
    w("\t\t\t);")
    w("\t\t\tbuildRules = (")
    w("\t\t\t);")
    w("\t\t\tdependencies = (")
    w("\t\t\t);")
    w(f"\t\t\tname = {APP_TARGET};")
    w("\t\t\tpackageProductDependencies = (")
    w(f"\t\t\t\t{ids['package_product']} /* {PACKAGE_PRODUCT} */,")
    w("\t\t\t);")
    w(f"\t\t\tproductName = {APP_TARGET};")
    w(f"\t\t\tproductReference = {ids['app_product']} /* {APP_TARGET}.app */;")
    w("\t\t\tproductType = \"com.apple.product-type.application\";")
    w("\t\t};")
    w(f"\t\t{ids['ui_target']} /* {UITEST_TARGET} */ = {{")
    w("\t\t\tisa = PBXNativeTarget;")
    w(f"\t\t\tbuildConfigurationList = {ids['ui_cfg_list']};")
    w("\t\t\tbuildPhases = (")
    w(f"\t\t\t\t{ids['ui_sources_phase']} /* Sources */,")
    w(f"\t\t\t\t{ids['ui_resources_phase']} /* Resources */,")
    w("\t\t\t);")
    w("\t\t\tbuildRules = (")
    w("\t\t\t);")
    w("\t\t\tdependencies = (")
    w(f"\t\t\t\t{ids['ui_dependency']} /* PBXTargetDependency */,")
    w("\t\t\t);")
    w(f"\t\t\tname = {UITEST_TARGET};")
    w(f"\t\t\tproductName = {UITEST_TARGET};")
    w(f"\t\t\tproductReference = {ids['ui_product']} /* {UITEST_TARGET}.xctest */;")
    w("\t\t\tproductType = \"com.apple.product-type.bundle.ui-testing\";")
    w("\t\t};")
    w("/* End PBXNativeTarget section */")

    # ---- PBXProject ----
    w("\n/* Begin PBXProject section */")
    w(f"\t\t{ids['project']} /* Project object */ = {{")
    w("\t\t\tisa = PBXProject;")
    w("\t\t\tattributes = {")
    w("\t\t\t\tBuildIndependentTargetsInParallel = 1;")
    w("\t\t\t\tLastSwiftUpdateCheck = 1600;")
    w("\t\t\t\tLastUpgradeCheck = 1600;")
    w("\t\t\t\tTargetAttributes = {")
    w(f"\t\t\t\t\t{ids['app_target']} = {{")
    w("\t\t\t\t\t\tCreatedOnToolsVersion = 16.0;")
    w("\t\t\t\t\t};")
    w(f"\t\t\t\t\t{ids['ui_target']} = {{")
    w("\t\t\t\t\t\tCreatedOnToolsVersion = 16.0;")
    w(f"\t\t\t\t\t\tTestTargetID = {ids['app_target']};")
    w("\t\t\t\t\t};")
    w("\t\t\t\t};")
    w("\t\t\t};")
    w(f"\t\t\tbuildConfigurationList = {ids['project_cfg_list']};")
    w("\t\t\tcompatibilityVersion = \"Xcode 14.0\";")
    w("\t\t\tdevelopmentRegion = en;")
    w("\t\t\thasScannedForEncodings = 0;")
    w("\t\t\tknownRegions = (")
    w("\t\t\t\ten,")
    w("\t\t\t\tBase,")
    w("\t\t\t);")
    w(f"\t\t\tmainGroup = {ids['main_group']};")
    w("\t\t\tpackageReferences = (")
    w(f"\t\t\t\t{ids['local_package']} /* XCLocalSwiftPackageReference \"..\" */,")
    w("\t\t\t);")
    w(f"\t\t\tproductRefGroup = {ids['products_group']} /* Products */;")
    w("\t\t\tprojectDirPath = \"\";")
    w("\t\t\tprojectRoot = \"\";")
    w("\t\t\ttargets = (")
    w(f"\t\t\t\t{ids['app_target']} /* {APP_TARGET} */,")
    w(f"\t\t\t\t{ids['ui_target']} /* {UITEST_TARGET} */,")
    w("\t\t\t);")
    w("\t\t};")
    w("/* End PBXProject section */")

    # ---- PBXResourcesBuildPhase ----
    w("\n/* Begin PBXResourcesBuildPhase section */")
    for phase, label in ((ids["app_resources_phase"], APP_TARGET), (ids["ui_resources_phase"], UITEST_TARGET)):
        w(f"\t\t{phase} /* Resources */ = {{")
        w("\t\t\tisa = PBXResourcesBuildPhase;")
        w("\t\t\tbuildActionMask = 2147483647;")
        w("\t\t\tfiles = (")
        w("\t\t\t);")
        w("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
        w("\t\t};")
    w("/* End PBXResourcesBuildPhase section */")

    # ---- PBXSourcesBuildPhase ----
    w("\n/* Begin PBXSourcesBuildPhase section */")
    for phase, target, sources in (
        (ids["app_sources_phase"], APP_TARGET, app_sources),
        (ids["ui_sources_phase"], UITEST_TARGET, ui_sources),
    ):
        w(f"\t\t{phase} /* Sources */ = {{")
        w("\t\t\tisa = PBXSourcesBuildPhase;")
        w("\t\t\tbuildActionMask = 2147483647;")
        w("\t\t\tfiles = (")
        for rel in sources:
            bid = oid("buildfile", target, rel)
            w(f"\t\t\t\t{bid} /* {Path(rel).name} in Sources */,")
        w("\t\t\t);")
        w("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
        w("\t\t};")
    w("/* End PBXSourcesBuildPhase section */")

    # ---- PBXTargetDependency ----
    w("\n/* Begin PBXTargetDependency section */")
    w(f"\t\t{ids['ui_dependency']} /* PBXTargetDependency */ = {{")
    w("\t\t\tisa = PBXTargetDependency;")
    w(f"\t\t\ttarget = {ids['app_target']} /* {APP_TARGET} */;")
    w(f"\t\t\ttargetProxy = {ids['ui_proxy']} /* PBXContainerItemProxy */;")
    w("\t\t};")
    w("/* End PBXTargetDependency section */")

    # ---- XCBuildConfiguration ----
    shared_base = {
        "ALWAYS_SEARCH_USER_PATHS": "NO",
        "CLANG_ENABLE_MODULES": "YES",
        "CLANG_ENABLE_OBJC_ARC": "YES",
        "COPY_PHASE_STRIP": "NO",
        "ENABLE_STRICT_OBJC_MSGSEND": "YES",
        "GCC_C_LANGUAGE_STANDARD": "gnu17",
        "IPHONEOS_DEPLOYMENT_TARGET": DEPLOYMENT_TARGET,
        "SDKROOT": "iphoneos",
        "SWIFT_VERSION": SWIFT_VERSION,
    }
    project_configs = {
        "Debug": dict(
            shared_base,
            DEBUG_INFORMATION_FORMAT="dwarf",
            ENABLE_TESTABILITY="YES",
            GCC_OPTIMIZATION_LEVEL="0",
            GCC_PREPROCESSOR_DEFINITIONS=["DEBUG=1", "$(inherited)"],
            MTL_ENABLE_DEBUG_INFO="INCLUDE_SOURCE",
            ONLY_ACTIVE_ARCH="YES",
            SWIFT_ACTIVE_COMPILATION_CONDITIONS="DEBUG $(inherited)",
            SWIFT_OPTIMIZATION_LEVEL="-Onone",
        ),
        "Release": dict(
            shared_base,
            DEBUG_INFORMATION_FORMAT="dwarf-with-dsym",
            ENABLE_NS_ASSERTIONS="NO",
            MTL_ENABLE_DEBUG_INFO="NO",
            SWIFT_COMPILATION_MODE="wholemodule",
            VALIDATE_PRODUCT="YES",
        ),
    }
    app_base = {
        "CODE_SIGNING_ALLOWED": "NO",
        "CODE_SIGNING_REQUIRED": "NO",
        "CODE_SIGN_ENTITLEMENTS": f"{APP_TARGET}/{APP_TARGET}.entitlements",
        "CODE_SIGN_IDENTITY": "",
        "CURRENT_PROJECT_VERSION": "1",
        "ENABLE_PREVIEWS": "YES",
        "GENERATE_INFOPLIST_FILE": "NO",
        "INFOPLIST_FILE": f"{APP_TARGET}/Info.plist",
        "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks"],
        "MARKETING_VERSION": "1.0",
        "PRODUCT_BUNDLE_IDENTIFIER": BUNDLE_ID,
        "PRODUCT_NAME": "$(TARGET_NAME)",
        "SWIFT_EMIT_LOC_STRINGS": "YES",
        "TARGETED_DEVICE_FAMILY": "1",
    }
    ui_base = {
        "CODE_SIGNING_ALLOWED": "NO",
        "CODE_SIGNING_REQUIRED": "NO",
        "CODE_SIGN_IDENTITY": "",
        "CURRENT_PROJECT_VERSION": "1",
        "GENERATE_INFOPLIST_FILE": "YES",
        "MARKETING_VERSION": "1.0",
        "PRODUCT_BUNDLE_IDENTIFIER": f"com.henghonglee.{UITEST_TARGET}",
        "PRODUCT_NAME": "$(TARGET_NAME)",
        "TARGETED_DEVICE_FAMILY": "1",
        "TEST_TARGET_NAME": APP_TARGET,
    }

    w("\n/* Begin XCBuildConfiguration section */")
    for name in ("Debug", "Release"):
        w(f"\t\t{ids[f'project_cfg_{name}']} /* {name} */ = {{")
        w("\t\t\tisa = XCBuildConfiguration;")
        w("\t\t\tbuildSettings = {")
        w(settings_block(project_configs[name], "\t\t\t"))
        w("\t\t\t};")
        w(f"\t\t\tname = {name};")
        w("\t\t};")
    for name in ("Debug", "Release"):
        w(f"\t\t{ids[f'app_cfg_{name}']} /* {name} */ = {{")
        w("\t\t\tisa = XCBuildConfiguration;")
        w("\t\t\tbuildSettings = {")
        w(settings_block(app_base, "\t\t\t"))
        w("\t\t\t};")
        w(f"\t\t\tname = {name};")
        w("\t\t};")
    for name in ("Debug", "Release"):
        w(f"\t\t{ids[f'ui_cfg_{name}']} /* {name} */ = {{")
        w("\t\t\tisa = XCBuildConfiguration;")
        w("\t\t\tbuildSettings = {")
        w(settings_block(ui_base, "\t\t\t"))
        w("\t\t\t};")
        w(f"\t\t\tname = {name};")
        w("\t\t};")
    w("/* End XCBuildConfiguration section */")

    # ---- XCConfigurationList ----
    w("\n/* Begin XCConfigurationList section */")
    for key, label in (
        ("project_cfg", f"PBXProject \"{APP_TARGET}\""),
        ("app_cfg", f"PBXNativeTarget \"{APP_TARGET}\""),
        ("ui_cfg", f"PBXNativeTarget \"{UITEST_TARGET}\""),
    ):
        w(f"\t\t{ids[f'{key}_list']} /* Build configuration list for {label} */ = {{")
        w("\t\t\tisa = XCConfigurationList;")
        w("\t\t\tbuildConfigurations = (")
        w(f"\t\t\t\t{ids[f'{key}_Debug']} /* Debug */,")
        w(f"\t\t\t\t{ids[f'{key}_Release']} /* Release */,")
        w("\t\t\t);")
        w("\t\t\tdefaultConfigurationIsVisible = 0;")
        w("\t\t\tdefaultConfigurationName = Release;")
        w("\t\t};")
    w("/* End XCConfigurationList section */")

    # ---- XCLocalSwiftPackageReference ----
    w("\n/* Begin XCLocalSwiftPackageReference section */")
    w(f"\t\t{ids['local_package']} /* XCLocalSwiftPackageReference \"..\" */ = {{")
    w("\t\t\tisa = XCLocalSwiftPackageReference;")
    w("\t\t\trelativePath = ..;")
    w("\t\t};")
    w("/* End XCLocalSwiftPackageReference section */")

    # ---- XCSwiftPackageProductDependency ----
    w("\n/* Begin XCSwiftPackageProductDependency section */")
    w(f"\t\t{ids['package_product']} /* {PACKAGE_PRODUCT} */ = {{")
    w("\t\t\tisa = XCSwiftPackageProductDependency;")
    w(f"\t\t\tproductName = {PACKAGE_PRODUCT};")
    w("\t\t};")
    w("/* End XCSwiftPackageProductDependency section */")

    w("\t};")
    w(f"\trootObject = {ids['project']} /* Project object */;")
    w("}")
    return "\n".join(out) + "\n"


SCHEME = """<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1600"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{app_target_id}"
               BuildableName = "{app}.app"
               BlueprintName = "{app}"
               ReferencedContainer = "container:{app}.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "NO"
            buildForProfiling = "NO"
            buildForArchiving = "NO"
            buildForAnalyzing = "NO">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{ui_target_id}"
               BuildableName = "{uitests}.xctest"
               BlueprintName = "{uitests}"
               ReferencedContainer = "container:{app}.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
         <TestableReference
            skipped = "NO">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{ui_target_id}"
               BuildableName = "{uitests}.xctest"
               BlueprintName = "{uitests}"
               ReferencedContainer = "container:{app}.xcodeproj">
            </BuildableReference>
         </TestableReference>
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{app_target_id}"
            BuildableName = "{app}.app"
            BlueprintName = "{app}"
            ReferencedContainer = "container:{app}.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{app_target_id}"
            BuildableName = "{app}.app"
            BlueprintName = "{app}"
            ReferencedContainer = "container:{app}.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""


def main() -> None:
    if PROJECT.exists():
        shutil.rmtree(PROJECT)
    (PROJECT / "xcshareddata" / "xcschemes").mkdir(parents=True)
    (PROJECT / "project.pbxproj").write_text(generate())
    (PROJECT / "xcshareddata" / "xcschemes" / f"{APP_TARGET}.xcscheme").write_text(
        SCHEME.format(
            app=APP_TARGET,
            uitests=UITEST_TARGET,
            app_target_id=oid("target", APP_TARGET),
            ui_target_id=oid("target", UITEST_TARGET),
        )
    )
    print(f"generated {PROJECT.relative_to(REPO)}")


if __name__ == "__main__":
    main()
