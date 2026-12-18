#!/usr/bin/env python3
"""Regenerate the checked-in iOS project using the Python standard library."""
import argparse
import hashlib
import json
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "SeatSwarm.xcodeproj"


def uid(label):
    return hashlib.sha256(label.encode()).hexdigest()[:24].upper()


def quote(text):
    return json.dumps(text, ensure_ascii=False)


def build_project():
    """Keep the app and its hosted StoreKit XCTest bundle in separate build phases."""
    sections = defaultdict(list)

    def obj(kind, label, fields):
        ident = uid(label)
        sections[kind].append(f"\t\t{ident} = {{isa = {kind}; {fields} }};")
        return ident

    def refs(items):
        return "(" + "".join(item + ", " for item in items) + ")"

    # A blue folder reference preserves asset names and subdirectories on device.
    extra_files = {
        "app/Assets": "folder",
        "content": "folder",
        "app/Assets.xcassets": "folder.assetcatalog",
        "config/Journey.storekit": "text",
        "app/Info.plist": "text.plist.xml",
        "app/PrivacyInfo.xcprivacy": "text.xml",
        "core/Venues/bus.json": "text.json",
        "tuning/default.json": "text.json",
        "replays/golden/ride.json": "text.json",
        "replays/golden/ride.hashes": "text",
    }
    sources = sorted(p.relative_to(ROOT).as_posix() for d in ("app", "core", "stageio", "flow")
                     for p in (ROOT / d).rglob("*.swift"))
    tests = sorted(p.relative_to(ROOT).as_posix() for p in (ROOT / "SeatSwarmStoreTests").rglob("*.swift"))
    basenames = set()
    for name in sources:
        base = Path(name).name.casefold()
        if base in basenames:
            raise SystemExit(f"Swift target has duplicate source basename {base}")
        basenames.add(base)

    children = defaultdict(list)
    compile_ids, resources = [], []
    test_compile, test_resources = [], []
    for name in sources + list(extra_files) + tests:
        path = Path(name)
        kind = extra_files.get(name, "sourcecode.swift")
        ref = obj("PBXFileReference", "file/" + name,
                  f'lastKnownFileType = {kind}; path = {quote(path.name)}; sourceTree = "<group>";')
        children[path.parent].append(ref)
        if name in tests or name == "config/Journey.storekit":
            build = obj("PBXBuildFile", "tests/build/" + name, f"fileRef = {ref};")
            (test_compile if name in tests else test_resources).append(build)
        elif name != "app/Info.plist":
            build = obj("PBXBuildFile", "build/" + name, f"fileRef = {ref};")
            (resources if name in extra_files else compile_ids).append(build)
        # Ensure all ancestors exist, even if a directory only contains groups.
        for ancestor in path.parents:
            children.setdefault(ancestor, [])

    for path in sorted(children, key=lambda p: (-len(p.parts), str(p))):
        if path == Path("."):
            continue
        ref = obj("PBXGroup", "group/" + path.as_posix(),
                  f'children = {refs(children[path])}; path = {quote(path.name)}; sourceTree = "<group>";')
        children[path.parent].append(ref)

    product = obj("PBXFileReference", "product",
                  "explicitFileType = wrapper.application; includeInIndex = 0; "
                  "path = SeatSwarm.app; sourceTree = BUILT_PRODUCTS_DIR;")
    test_product = obj("PBXFileReference", "test-product",
                       "explicitFileType = wrapper.cfbundle; includeInIndex = 0; "
                       "path = SeatSwarmStoreTests.xctest; sourceTree = BUILT_PRODUCTS_DIR;")
    products = obj("PBXGroup", "products",
                   f'children = ({product}, {test_product},); name = Products; sourceTree = "<group>";')
    main = obj("PBXGroup", "main",
               f'children = {refs(children[Path(".")] + [products])}; sourceTree = "<group>";')

    def phase(kind, files, owner=""):
        return obj("PBX" + kind + "BuildPhase", owner + "phase/" + kind,
                   f"buildActionMask = 2147483647; files = {refs(files)}; "
                   "runOnlyForDeploymentPostprocessing = 0;")

    phases = [phase("Sources", compile_ids), phase("Frameworks", []), phase("Resources", resources)]
    test_phases = [phase("Sources", test_compile, "tests/"), phase("Frameworks", [], "tests/"),
                   phase("Resources", test_resources, "tests/")]

    project_common = {
        "ALWAYS_SEARCH_USER_PATHS": "NO", "CLANG_ENABLE_MODULES": "YES",
        "CLANG_ENABLE_OBJC_ARC": "YES", "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
        "IPHONEOS_DEPLOYMENT_TARGET": "16.0", "SDKROOT": "iphoneos",
        "SWIFT_VERSION": "5.0",
    }
    app_common = {
        "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
        "CODE_SIGN_STYLE": "Automatic", "CURRENT_PROJECT_VERSION": "11",
        "GENERATE_INFOPLIST_FILE": "NO", "INFOPLIST_FILE": "app/Info.plist",
        "LD_RUNPATH_SEARCH_PATHS": "$(inherited) @executable_path/Frameworks",
        "MARKETING_VERSION": "0.9.0",
        "PRODUCT_BUNDLE_IDENTIFIER": "ai.foxforgestudio.SeatSwarmPrototype",
        "PRODUCT_NAME": "$(TARGET_NAME)",
        "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator", "SUPPORTS_MACCATALYST": "NO",
        "SWIFT_EMIT_LOC_STRINGS": "NO", "TARGETED_DEVICE_FAMILY": "1,2",
    }
    test_common = {
        "BUNDLE_LOADER": "$(TEST_HOST)", "CODE_SIGN_STYLE": "Automatic",
        "CURRENT_PROJECT_VERSION": app_common["CURRENT_PROJECT_VERSION"],
        "ENABLE_TESTING_SEARCH_PATHS": "YES", "GENERATE_INFOPLIST_FILE": "YES",
        "LD_RUNPATH_SEARCH_PATHS": "$(inherited) @executable_path/Frameworks @loader_path/Frameworks",
        "MARKETING_VERSION": app_common["MARKETING_VERSION"],
        "OTHER_LDFLAGS": "$(inherited) -framework StoreKitTest",
        "PRODUCT_BUNDLE_IDENTIFIER": "ai.foxforgestudio.SeatSwarmStoreTests",
        "PRODUCT_NAME": "$(TARGET_NAME)", "SKIP_INSTALL": "YES",
        "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator", "SUPPORTS_MACCATALYST": "NO",
        "TARGETED_DEVICE_FAMILY": "1,2",
        "TEST_HOST": "$(BUILT_PRODUCTS_DIR)/SeatSwarm.app/SeatSwarm",
    }
    debug = {"DEBUG_INFORMATION_FORMAT": "dwarf", "ENABLE_TESTABILITY": "YES",
             "GCC_OPTIMIZATION_LEVEL": "0", "ONLY_ACTIVE_ARCH": "YES",
             "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG $(inherited)",
             "SWIFT_OPTIMIZATION_LEVEL": "-Onone"}
    release = {"DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym", "SWIFT_COMPILATION_MODE": "wholemodule",
               "SWIFT_OPTIMIZATION_LEVEL": "-O", "VALIDATE_PRODUCT": "YES"}

    def configs(owner, common):
        ids = []
        for name, values in [("Debug", debug), ("Release", release)]:
            cfg = dict(common)
            if owner == "project":
                cfg.update(values)
            settings = "\n".join(f"\t\t\t{k} = {quote(v)};" for k, v in sorted(cfg.items()))
            ids.append(obj("XCBuildConfiguration", owner + "/" + name,
                           f"buildSettings = {{\n{settings}\n\t\t}}; name = {name};"))
        return obj("XCConfigurationList", owner + "/configs", f"buildConfigurations = {refs(ids)}; "
                   "defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;")

    target_cfg = configs("app", app_common)
    project_cfg = configs("project", project_common)
    target = obj("PBXNativeTarget", "target",
                 f"buildConfigurationList = {target_cfg}; buildPhases = {refs(phases)}; "
                 "buildRules = (); dependencies = (); name = SeatSwarm; productName = SeatSwarm; "
                 f'productReference = {product}; productType = "com.apple.product-type.application";')
    proxy = obj("PBXContainerItemProxy", "test-proxy",
                f'containerPortal = {uid("project")}; proxyType = 1; remoteGlobalIDString = {target}; '
                'remoteInfo = SeatSwarm;')
    dependency = obj("PBXTargetDependency", "test-host-dependency",
                     f"target = {target}; targetProxy = {proxy};")
    test_cfg = configs("tests", test_common)
    test_target = obj("PBXNativeTarget", "test-target",
                      f"buildConfigurationList = {test_cfg}; buildPhases = {refs(test_phases)}; "
                      f"buildRules = (); dependencies = ({dependency},); name = SeatSwarmStoreTests; "
                      f'productName = SeatSwarmStoreTests; productReference = {test_product}; '
                      'productType = "com.apple.product-type.bundle.unit-test";')
    root = obj("PBXProject", "project",
               "attributes = { BuildIndependentTargetsInParallel = YES; LastSwiftUpdateCheck = 1530; "
               "LastUpgradeCheck = 1530; TargetAttributes = { "
               f"{target} = {{ CreatedOnToolsVersion = 15.3; }}; "
               f"{test_target} = {{ CreatedOnToolsVersion = 15.3; TestTargetID = {target}; }}; }}; }}; "
               f'buildConfigurationList = {project_cfg}; compatibilityVersion = "Xcode 14.0"; '
               f"developmentRegion = en; hasScannedForEncodings = 0; knownRegions = (en, Base,); "
               f"mainGroup = {main}; productRefGroup = {products}; "
               f'projectDirPath = ""; projectRoot = ""; targets = ({target}, {test_target},);')
    lines = ["// !$*UTF8*$!", "{", "\tarchiveVersion = 1;", "\tclasses = {};",
             "\tobjectVersion = 56;", "\tobjects = {"]
    for kind, records in sorted(sections.items()):
        lines.extend(["", f"/* Begin {kind} section */", *records, f"/* End {kind} section */"])
    lines.extend(["\t};", f"\trootObject = {root};", "}", ""])
    return "\n".join(lines)


def build_scheme(store=False, tests=False):
    app = (f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{uid("target")}" '
           'BuildableName="SeatSwarm.app" BlueprintName="SeatSwarm" '
           'ReferencedContainer="container:SeatSwarm.xcodeproj"/>')
    local = ""
    test_entry = ""
    testables = "<Testables/>"
    if tests:
        bundle = (f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{uid("test-target")}" '
                  'BuildableName="SeatSwarmStoreTests.xctest" BlueprintName="SeatSwarmStoreTests" '
                  'ReferencedContainer="container:SeatSwarm.xcodeproj"/>')
        test_entry = f"""
      <BuildActionEntry buildForTesting="YES" buildForRunning="NO" buildForProfiling="NO" buildForArchiving="NO" buildForAnalyzing="NO">
        {bundle}
      </BuildActionEntry>"""
        # All SKTestSession instances share a single transaction history on a device.
        testables = f"""<Testables>
      <TestableReference skipped="NO" parallelizable="NO">
        {bundle}
      </TestableReference>
    </Testables>"""
    if store or tests:
        local = """
    <CommandLineArguments>
      <CommandLineArgument argument="-store" isEnabled="YES"/>
    </CommandLineArguments>
    <StoreKitConfigurationFileReference identifier="../../config/Journey.storekit"/>"""
    return f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1530" version="1.7">
  <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
    <BuildActionEntries>
      <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">
        {app}
      </BuildActionEntry>{test_entry}
    </BuildActionEntries>
  </BuildAction>
  <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES">
    {testables}
    <MacroExpansion>{app}</MacroExpansion>
  </TestAction>
  <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES">
    <BuildableProductRunnable runnableDebuggingMode="0">{app}</BuildableProductRunnable>{local}
  </LaunchAction>
  <ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES">
    <BuildableProductRunnable runnableDebuggingMode="0">{app}</BuildableProductRunnable>
  </ProfileAction>
  <AnalyzeAction buildConfiguration="Debug"/>
  <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
'''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Fail if the checked-in project is stale")
    args = parser.parse_args()
    files = {
        PROJECT / "project.pbxproj": build_project(),
        PROJECT / "xcshareddata/xcschemes/SeatSwarm.xcscheme": build_scheme(),
        PROJECT / "xcshareddata/xcschemes/LocalStore.xcscheme": build_scheme(store=True),
        PROJECT / "xcshareddata/xcschemes/SeatSwarmStoreTests.xcscheme": build_scheme(tests=True),
    }
    for path, data in files.items():
        if args.check:
            if not path.exists() or path.read_text(encoding="utf-8") != data:
                sys.exit("Stale Xcode project. Run python3 tools/make_project.py")
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(data, encoding="utf-8")
    print("SeatSwarm.xcodeproj is in sync.")


if __name__ == "__main__":
    main()
