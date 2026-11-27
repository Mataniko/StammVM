#!/usr/bin/env python3
"""
StammVM Automated Engine Generator & Dependency Resolver
Parses configure.engine, module.mk, and engine source manifests across all engines,
evaluating sub-engine flags, mapping dependencies and internal components to modular
CMake targets, and emitting generated_engines.cmake and plugin tables.
"""

import sys
import os
import re
import argparse
import hashlib

# Subsystem / library target mappings
DEPENDENCY_TARGET_MAP = {
    # External libraries ([deps])
    "zlib": "ZLIB::ZLIB",
    "lua": "StammVM::Lua",
    "tinygl": "StammVM::TinyGL",
    "opengl": "SDL3::SDL3",
    "flac": "StammVM::AudioCodecs",
    "mad": "StammVM::AudioCodecs",
    "vorbis": "StammVM::AudioCodecs",
    "theoradec": "StammVM::VideoMedia",
    "png": "StammVM::Image",
    "jpeg": "StammVM::Image",
    
    # Internal modular components ([components])
    "midi": "StammVM::AudioMIDI",
    "opl": "StammVM::AudioOPL",
    "fmtowns_pc98_audio": "StammVM::AudioFMTowns",
    "sid_audio": "StammVM::AudioSID",
    "softsynth": "StammVM::AudioSoftSynth",
    "soundfont": "StammVM::AudioSoundFont",
    "vgmtrans_audio": "StammVM::AudioSoundFont",
    "adpcm": "StammVM::AudioCodecs",
    "trackers": "StammVM::AudioTrackers",
    "macgui": "StammVM::MacGUI",
    "mactoolbox": "StammVM::MacToolbox",
    "mfc": "StammVM::MFC",
    "bink": "StammVM::VideoMedia",
    "subtitles": "StammVM::Video",
}

# Explicit subsystem component mappings for engines whose configure.engine does not enumerate all internal components
ENGINE_EXTRA_COMPONENTS = {
    "scumm": ["macgui", "tinygl", "bink"],
    "wage": ["macgui"],
    "colony": ["macgui"],
    "fool": ["macgui"],
    "director": ["macgui", "mactoolbox"],
    "macs2": ["macgui", "mactoolbox"],
    "macventure": ["macgui"],
    "glk": ["macgui"],
    "asylum": ["mfc"],
    "watchmaker": ["mfc"],
    "grim": ["lua", "tinygl"],
    "myst3": ["lua", "tinygl", "bink"],
    "freescape": ["tinygl"],
    "stark": ["tinygl"],
    "playground3d": ["tinygl"],
    "sword25": ["bink"],
    "zvision": ["bink"],
    "wintermute": ["bink"],
}

OPTIONAL_SUBSYSTEM_TARGETS = {
    "StammVM::AudioFMTowns",
    "StammVM::AudioSID",
    "StammVM::AudioSoundFont",
    "StammVM::MacGUI",
    "StammVM::MacToolbox",
    "StammVM::MFC",
    "StammVM::TinyGL",
    "StammVM::Lua",
    "StammVM::VideoMedia",
}

UNSUPPORTED_DEPS = {
    "opengl_game_shaders", "opengl_shaders", "opengl_game_classic", "enet", "cloud", "libcurl"
}

# Architecture-specific assembly files that require vintage assemblers/toolchains
EXCLUDED_ASM_PATTERNS = [
    "_arm.s", "_arm.asm", "_m68k.s", "_m68k.asm"
]


def parse_configure_engine(cfg_path):
    """Parses configure.engine file extracting dependencies, components, subengines."""
    info = {
        "name": "",
        "desc": "",
        "build_by_default": "yes",
        "subengines": [],
        "deps": [],
        "components": [],
        "subengine_info": {}
    }
    
    with open(cfg_path, "r", encoding="utf-8", errors="ignore") as f:
        content = f.read()

    # Normalize line continuations
    content = re.sub(r'\\\s*\n', ' ', content)
    
    # Match add_engine
    engine_m = re.search(r'add_engine\s+([a-zA-Z0-9_]+)\s+"([^"]*)"\s+([^\s]+)(?:\s+"([^"]*)")?(?:\s+"([^"]*)")?(?:\s+"([^"]*)")?(?:\s+"([^"]*)")?', content)
    if engine_m:
        info["name"] = engine_m.group(1)
        info["desc"] = engine_m.group(2)
        info["build_by_default"] = engine_m.group(3)
        info["subengines"] = engine_m.group(4).split() if engine_m.group(4) else []
        info["deps"] = engine_m.group(6).split() if engine_m.group(6) else []
        info["components"] = engine_m.group(7).split() if engine_m.group(7) else []

    # Match add_engine_sub
    for sub_m in re.finditer(r'add_engine_sub\s+([a-zA-Z0-9_]+)\s+([^\s]+)(?:\s+"([^"]*)")?(?:\s+"([^"]*)")?(?:\s+"([^"]*)")?(?:\s+"([^"]*)")?', content):
        sub_name = sub_m.group(1)
        sub_default = sub_m.group(2)
        sub_deps = sub_m.group(5).split() if sub_m.group(5) else []
        sub_comps = sub_m.group(6).split() if sub_m.group(6) else []
        info["subengine_info"][sub_name.lower()] = {
            "default": sub_default,
            "deps": sub_deps,
            "components": sub_comps
        }

    return info


def parse_module_mk(mk_path, engine_dir):
    """Parses module.mk extracting base and conditional source files using a condition stack."""
    base_sources = []
    conditional_sources = {}
    
    with open(mk_path, "r", encoding="utf-8", errors="ignore") as f:
        content = f.read()

    # Normalize line continuations and strip $(MODULE)/ prefixes
    content = re.sub(r'\\\s*\n', ' ', content)
    content = content.replace("$(MODULE)/", "").replace("$MODULE/", "").replace("$(MODULE)", "").replace("$MODULE", "")
    
    # Extract and expand custom Makefile variable definitions
    var_defs = {}
    for var_m in re.finditer(r'^([A-Za-z0-9_]+)\s*(?::=|=|\+=)\s*(.+)$', content, re.MULTILINE):
        var_name = var_m.group(1).strip()
        var_val = var_m.group(2).strip()
        if var_name not in ["MODULE", "MODULE_OBJS", "DETECT_OBJS"]:
            var_defs[var_name] = var_val
            
    for var_name, var_val in var_defs.items():
        content = content.replace(f"$({var_name})", var_val)
    
    condition_stack = []
    
    for line in content.splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        
        # Check ifdef condition
        ifdef_m = re.match(r'ifdef\s+([A-Za-z0-9_]+)', line)
        if ifdef_m:
            condition_stack.append(ifdef_m.group(1))
            continue
            
        ifndef_m = re.match(r'ifndef\s+([A-Za-z0-9_]+)', line)
        if ifndef_m:
            condition_stack.append(f"!{ifndef_m.group(1)}")
            continue
            
        if line == "endif":
            if condition_stack:
                condition_stack.pop()
            continue
            
        if "MODULE_OBJS" in line or "DETECT_OBJS" in line:
            # Determine active condition from the nearest enclosing positive condition
            active_condition = None
            for cond in reversed(condition_stack):
                if not cond.startswith("!"):
                    active_condition = cond
                    break

            objs = re.findall(r'([\w/\-\.]+)\.o', line)
            for obj in objs:
                cpp_file = obj + ".cpp"
                c_file = obj + ".c"
                
                target_file = None
                if os.path.exists(os.path.join(engine_dir, cpp_file)):
                    target_file = cpp_file
                elif os.path.exists(os.path.join(engine_dir, c_file)):
                    target_file = c_file
                    
                if target_file:
                    if active_condition is None or active_condition in ["USE_TINYGL"]:
                        if target_file not in base_sources:
                            base_sources.append(target_file)
                    else:
                        # Skip descoped features & ASM
                        if any(term in active_condition for term in [
                            "USE_ARM", "USE_M68K", "USE_ENET", "USE_CLOUD", "USE_LIBCURL",
                            "USE_OPENGL", "USE_GLES", "USE_DISCORD", "USE_TTS", "USE_RETROACHIEVEMENTS",
                            "USE_IMGUI"
                        ]):
                            continue
                        if active_condition not in conditional_sources:
                            conditional_sources[active_condition] = []
                        if target_file not in conditional_sources[active_condition]:
                            conditional_sources[active_condition].append(target_file)
                            
    # Guarantee detection.cpp is included if present
    if os.path.exists(os.path.join(engine_dir, "detection.cpp")) and "detection.cpp" not in base_sources:
        base_sources.append("detection.cpp")
        
    return base_sources, conditional_sources


def get_engine_sources(engine_dir, engine_name):
    """Returns base sources and conditional source blocks for an engine."""
    mk_path = os.path.join(engine_dir, "module.mk")
    if os.path.exists(mk_path):
        base, cond = parse_module_mk(mk_path, engine_dir)
        if base:
            return base, cond
            
    # Fallback to scanning directory
    scanned = []
    for root, _, files in os.walk(engine_dir):
        for f in sorted(files):
            if f.endswith((".cpp", ".c")):
                rel = os.path.relpath(os.path.join(root, f), engine_dir).replace("\\", "/")
                scanned.append(rel)
    return scanned, {}


def compute_manifest_fingerprint(engines_dir, script_path):
    """Computes a SHA256 digest over engine directory names, manifest mtime/size, and the generator script."""
    hasher = hashlib.sha256()
    
    # 1. Generator script metadata
    if os.path.exists(script_path):
        hasher.update(f"script:{os.path.getmtime(script_path)}:{os.path.getsize(script_path)}\n".encode())
    
    # 2. Sorted list of engine directory names
    engine_dirs = sorted([d for d in os.listdir(engines_dir) if os.path.isdir(os.path.join(engines_dir, d))])
    for d in engine_dirs:
        hasher.update(f"dir:{d}\n".encode())
        d_path = os.path.join(engines_dir, d)
        
        # 3. configure.engine metadata
        cfg = os.path.join(d_path, "configure.engine")
        if os.path.exists(cfg):
            hasher.update(f"cfg:{d}:{os.path.getmtime(cfg)}:{os.path.getsize(cfg)}\n".encode())
            
        # 4. module.mk metadata
        mk = os.path.join(d_path, "module.mk")
        if os.path.exists(mk):
            hasher.update(f"mk:{d}:{os.path.getmtime(mk)}:{os.path.getsize(mk)}\n".encode())
            
    return hasher.hexdigest()


def write_if_changed(target_path, new_content):
    """Writes content to target_path only if file does not exist or content differs, preserving mtime."""
    if os.path.exists(target_path):
        try:
            with open(target_path, "r", encoding="utf-8") as f:
                existing = f.read()
            if existing == new_content:
                return False  # Unchanged, timestamp preserved
        except Exception:
            pass
            
    os.makedirs(os.path.dirname(os.path.abspath(target_path)), exist_ok=True)
    with open(target_path, "w", encoding="utf-8") as f:
        f.write(new_content)
    return True


def generate_engines(engines_dir, output_cmake_path, plugins_table_path, detection_table_path, cache_file_path=None, force=False):
    script_path = os.path.abspath(__file__)
    
    # 1. Compute composite fingerprint
    fingerprint = compute_manifest_fingerprint(engines_dir, script_path)
    
    # 2. Check cache hit
    if not force and cache_file_path and os.path.exists(cache_file_path):
        if os.path.exists(output_cmake_path) and os.path.exists(plugins_table_path) and os.path.exists(detection_table_path):
            try:
                with open(cache_file_path, "r", encoding="utf-8") as f:
                    cached_hash = f.read().strip()
                if cached_hash == fingerprint:
                    print("[Engine Generator] Engine manifests unchanged (cached), skipping generation.")
                    return
            except Exception:
                pass
                
    engine_dirs = sorted([d for d in os.listdir(engines_dir) if os.path.isdir(os.path.join(engines_dir, d))])
    
    cmake_lines = []
    cmake_lines.append("# ====================================================================")
    cmake_lines.append("# Auto-generated by StammVM Engine Generator - DO NOT EDIT MANUALLY")
    cmake_lines.append("# ====================================================================\n")
    cmake_lines.append("set(ENGINE_OBJECT_LIST \"\")")
    cmake_lines.append("set(STAMMVM_ACTIVE_SUBSYSTEMS \"\")\n")
    
    plugins_table_lines = ["// Auto-generated by StammVM Engine Generator - DO NOT EDIT\n"]
    detection_table_lines = ["// Auto-generated by StammVM Engine Generator - DO NOT EDIT\n"]
    
    for engine_name in engine_dirs:
        engine_path = os.path.join(engines_dir, engine_name)
        cfg_path = os.path.join(engine_path, "configure.engine")
        
        eng_upper = engine_name.upper()
        target_name = f"scummvm_engine_{engine_name}"
        
        # Parse configure.engine
        if os.path.exists(cfg_path):
            cfg_info = parse_configure_engine(cfg_path)
        else:
            cfg_info = {
                "name": engine_name,
                "desc": engine_name,
                "build_by_default": "yes",
                "subengines": [],
                "deps": [],
                "components": [],
                "subengine_info": {}
            }
            
        # Filter out engines with unsupported gating dependencies
        extra_comps = ENGINE_EXTRA_COMPONENTS.get(engine_name, [])
        all_features = [f.lower() for f in (cfg_info["deps"] + cfg_info["components"] + extra_comps)]
        unsupported = [f for f in all_features if f in UNSUPPORTED_DEPS]
        if unsupported:
            cmake_lines.append(f"# Engine: {engine_name} ({cfg_info.get('desc', engine_name)}) - Disabled (requires unsupported deps: {', '.join(unsupported)})")
            continue
            
        base_sources, cond_sources = get_engine_sources(engine_path, engine_name)
        if not base_sources:
            continue
            
        # Determine dependencies & components to link
        all_deps_and_comps = set(cfg_info["deps"] + cfg_info["components"] + extra_comps)
        linked_targets = []
        for dep in sorted(all_deps_and_comps):
            tgt = DEPENDENCY_TARGET_MAP.get(dep.lower())
            if tgt and tgt not in linked_targets:
                linked_targets.append(tgt)
                
        base_optional_subsystems = [t for t in linked_targets if t in OPTIONAL_SUBSYSTEM_TARGETS]
                
        cmake_lines.append(f"# Engine: {engine_name} ({cfg_info.get('desc', engine_name)})")
        cmake_lines.append(f"if(ENABLE_{eng_upper})")
        cmake_lines.append(f"    add_library({target_name} OBJECT")
        for src in sorted(base_sources):
            cmake_lines.append(f"        ${{CMAKE_CURRENT_SOURCE_DIR}}/{engine_name}/{src}")
        cmake_lines.append("    )")
        
        if base_optional_subsystems:
            cmake_lines.append(f"    list(APPEND STAMMVM_ACTIVE_SUBSYSTEMS {' '.join(base_optional_subsystems)})")
        
        # Declare subengine options and definitions dynamically from configure.engine
        for subeng in cfg_info.get("subengines", []):
            sub_upper = subeng.upper()
            sub_def = cfg_info.get("subengine_info", {}).get(subeng.lower(), {}).get("default", "yes")
            sub_default_val = "ON" if sub_def == "yes" else "OFF"
            
            sub_info = cfg_info.get("subengine_info", {}).get(subeng.lower(), {})
            sub_deps_and_comps = set(sub_info.get("deps", []) + sub_info.get("components", []))
            sub_subsystems = [DEPENDENCY_TARGET_MAP[d.lower()] for d in sorted(sub_deps_and_comps) if d.lower() in DEPENDENCY_TARGET_MAP and DEPENDENCY_TARGET_MAP[d.lower()] in OPTIONAL_SUBSYSTEM_TARGETS]
            
            cmake_lines.append(f"    if(NOT DEFINED ENABLE_{sub_upper})")
            cmake_lines.append(f"        set(ENABLE_{sub_upper} {sub_default_val} CACHE BOOL \"Enable {subeng} subengine\")")
            cmake_lines.append(f"    endif()")
            cmake_lines.append(f"    if(ENABLE_{sub_upper})")
            cmake_lines.append(f"        target_compile_definitions({target_name} PRIVATE ENABLE_{sub_upper})")
            if sub_subsystems:
                cmake_lines.append(f"        list(APPEND STAMMVM_ACTIVE_SUBSYSTEMS {' '.join(sub_subsystems)})")
            cmake_lines.append(f"    endif()")
            
        # Conditional source groups
        for cond, sources in cond_sources.items():
            cmake_lines.append(f"    if({cond})")
            cmake_lines.append(f"        target_sources({target_name} PRIVATE")
            for src in sorted(sources):
                cmake_lines.append(f"            ${{CMAKE_CURRENT_SOURCE_DIR}}/{engine_name}/{src}")
            cmake_lines.append("        )")
            cmake_lines.append(f"    endif()")
            
        # Compile definitions
        cmake_lines.append(f"    target_compile_definitions({target_name} PRIVATE")
        cmake_lines.append(f"        ENABLE_{eng_upper}")
        cmake_lines.append(f"        ENABLE_{eng_upper}_DETECTION")
        cmake_lines.append("    )")
        
        # Target Linkage (Demand-Driven Subsystem Activation & Core Include Interface)
        engine_links = ["StammVM::Includes"] + linked_targets
        cmake_lines.append(f"    target_link_libraries({target_name} PRIVATE {' '.join(engine_links)})")
        cmake_lines.append(f"    target_compile_features({target_name} PUBLIC cxx_std_20)")
            
        cmake_lines.append(f"    stammvm_apply_pch({target_name})")
        cmake_lines.append(f"    list(APPEND ENGINE_OBJECT_LIST $<TARGET_OBJECTS:{target_name}>)")
        cmake_lines.append(f"endif()\n")
        
        # Plugins tables: StammVM uses static plugin auto-registration (REGISTER_PLUGIN_STATIC)
        # plugins_table.h and detection_table.h remain empty header stubs
        pass
        
    # Transitive subsystem resolution & object list construction
    cmake_lines.append("# ====================================================================")
    cmake_lines.append("# Transitive Subsystem Resolution & Object Aggregation")
    cmake_lines.append("# ====================================================================")
    cmake_lines.append("if(\"StammVM::MacToolbox\" IN_LIST STAMMVM_ACTIVE_SUBSYSTEMS)")
    cmake_lines.append("    list(APPEND STAMMVM_ACTIVE_SUBSYSTEMS StammVM::MacGUI)")
    cmake_lines.append("endif()")
    cmake_lines.append("")
    cmake_lines.append("if(STAMMVM_ACTIVE_SUBSYSTEMS)")
    cmake_lines.append("    list(REMOVE_DUPLICATES STAMMVM_ACTIVE_SUBSYSTEMS)")
    cmake_lines.append("endif()")
    cmake_lines.append("")
    cmake_lines.append("set(STAMMVM_ACTIVE_SUBSYSTEM_OBJECTS \"\")")
    cmake_lines.append("foreach(subsys IN LISTS STAMMVM_ACTIVE_SUBSYSTEMS)")
    cmake_lines.append("    list(APPEND STAMMVM_ACTIVE_SUBSYSTEM_OBJECTS $<TARGET_OBJECTS:${subsys}>)")
    cmake_lines.append("endforeach()\n")
        
    cmake_changed = write_if_changed(output_cmake_path, "\n".join(cmake_lines))
    plugins_changed = write_if_changed(plugins_table_path, "".join(plugins_table_lines))
    detection_changed = write_if_changed(detection_table_path, "".join(detection_table_lines))
    
    # Update cache hash file
    if cache_file_path:
        os.makedirs(os.path.dirname(os.path.abspath(cache_file_path)), exist_ok=True)
        with open(cache_file_path, "w", encoding="utf-8") as f:
            f.write(fingerprint)
            
    changes = []
    if cmake_changed: changes.append("cmake targets")
    if plugins_changed: changes.append("plugins table")
    if detection_changed: changes.append("detection table")
    
    if changes:
        print(f"[Engine Generator] Generated {len(engine_dirs)} engines (updated: {', '.join(changes)}).")
    else:
        print(f"[Engine Generator] Verified {len(engine_dirs)} engines (all outputs up-to-date, timestamps preserved).")


def main():
    parser = argparse.ArgumentParser(description="StammVM Engine Generator")
    parser.add_argument("--engines-dir", default=os.path.join(os.path.dirname(__file__), "..", "engines"))
    parser.add_argument("--output-cmake", required=True)
    parser.add_argument("--plugins-table", required=True)
    parser.add_argument("--detection-table", required=True)
    parser.add_argument("--cache-file", default=None, help="Path to cache hash file for fast skip")
    parser.add_argument("--force", action="store_true", help="Force regeneration ignoring cache")
    args = parser.parse_args()
    
    generate_engines(
        os.path.abspath(args.engines_dir),
        os.path.abspath(args.output_cmake),
        os.path.abspath(args.plugins_table),
        os.path.abspath(args.detection_table),
        cache_file_path=os.path.abspath(args.cache_file) if args.cache_file else None,
        force=args.force
    )

if __name__ == "__main__":
    main()
