#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Archoera Music Player - Build Script (Python)
Windows-focused, uses Visual Studio for C++ compilation
"""

import os
import sys
import subprocess
import shutil
import argparse
import time
from pathlib import Path

# ==============================================================================
# Configuration
# ==============================================================================

APP_NAME = "Archoera Music"
APP_VERSION = "1.1.0"

ROOT = Path(__file__).parent.resolve()
PROJECT_DIR = ROOT  # Alias for clarity
API_DIR = ROOT / "nodejs_api"
FLUTTER_DIR = ROOT / "flutter_frontend"
RUST_DIR = ROOT / "rust_downloader"
CPP_DIR = ROOT / "core_cpp"
BUILD_DIR = ROOT / "buildx"
RELEASE_DIR = BUILD_DIR / "release"

error_count = 0
warning_count = 0

# ==============================================================================
# Terminal output helpers
# ==============================================================================

def banner():
    print()
    print("  +==========================================+")
    print("  |                                          |")
    print(f"  |       Archoera Music Builder v{APP_VERSION}    |")
    print("  |                                          |")
    print("  +==========================================+")
    print()

def step(label, msg):
    print()
    print(f"  [INFO] [{label}] {msg}")

def substep(msg):
    print(f"       {msg}")

def result(ok, msg):
    global error_count
    if ok:
        print(f"       [INFO] {msg}")
    else:
        print(f"       [ERROR] {msg}")
        error_count += 1

def warn(msg):
    global warning_count
    print(f"       [WARN] {msg}")
    warning_count += 1

def skip(msg):
    print(f"       [WARN] [SKIP] {msg}")

def mb(path):
    """Get file size in MB"""
    try:
        return round(path.stat().st_size / (1024 * 1024), 2)
    except:
        return 0.0

# ==============================================================================
# Shell helpers
# ==============================================================================

def run(cmd, args=None, cwd=None, capture=False, check=False):
    """Run a command with proper handling"""
    if args is None:
        args = []
    full_cmd = [cmd] + args
    
    cwd = cwd or ROOT
    
    try:
        if capture:
            proc = subprocess.run(
                full_cmd,
                cwd=cwd,
                capture_output=True,
                text=True,
                encoding='utf-8',
                errors='replace',
                shell=True,
                env={**os.environ, "PYTHONIOENCODING": "utf-8"}
            )
            return proc.returncode, proc.stdout, proc.stderr
        else:
            # Stream output directly
            proc = subprocess.Popen(
                full_cmd,
                cwd=cwd,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                text=True,
                encoding='utf-8',
                errors='replace',
                shell=True,
                env={**os.environ, "PYTHONIOENCODING": "utf-8"}
            )
            for line in proc.stdout:
                print(f"       {line.rstrip()}")
            proc.wait()
            return proc.returncode, "", ""
    except Exception as e:
        return 1, "", str(e)

def run_ok(cmd, args=None, cwd=None):
    code, _, _ = run(cmd, args, cwd, capture=True)
    return code == 0

def has_cmd(cmd):
    """Check if a command exists"""
    try:
        subprocess.run([cmd, "--version"], capture_output=True, shell=True)
        return True
    except:
        return False

# ==============================================================================
# Build steps
# ==============================================================================

def build_api():
    """Build Node.js API service"""
    step("API", "Building Node.js API service...")
    
    # Check if critical dependencies are installed (including devDependencies for types)
    nm_dir = API_DIR / "node_modules"
    has_express = (nm_dir / "express").exists()
    has_types_node = (nm_dir / "@types" / "node").exists()
    
    if not has_express or not has_types_node:
        substep("Installing dependencies...")
        # Install all dependencies including devDependencies for TypeScript types
        code, out, err = run("npm", ["install"], cwd=API_DIR, capture=True)
        if code != 0:
            if err:
                for line in err.strip().split('\n'):
                    if line.strip():
                        print(f"       [ERROR] {line}")
            if out:
                for line in out.strip().split('\n'):
                    if line.strip():
                        print(f"       [ERROR] {line}")
            result(False, "npm install failed")
            return False
    
    # Compile TypeScript
    substep("Compiling TypeScript...")
    code, out, err = run("npm", ["run", "build"], cwd=API_DIR, capture=True)
    if code != 0:
        if err:
            for line in err.strip().split('\n'):
                if line.strip():
                    print(f"       [ERROR] {line}")
        if out:
            for line in out.strip().split('\n'):
                if line.strip():
                    print(f"       [ERROR] {line}")
        result(False, "TypeScript compilation failed")
        return False
    
    # Bundle with esbuild
    substep("Bundling with esbuild...")
    code, out, err = run("npm", ["run", "bundle"], cwd=API_DIR)
    if code != 0:
        result(False, "esbuild bundle failed")
        return False
    
    bundle_path = API_DIR / "bundle" / "archoera-api.mjs"
    if bundle_path.exists():
        result(True, f"API bundle: {mb(bundle_path)} MB")
        return True
    else:
        result(False, "API bundle not found")
        return False

def detect_vs_generator():
    """Detect Visual Studio CMake generator"""
    # Check cmake --help for available generators (most reliable)
    code, out, err = run("cmake", ["--help"], capture=True)
    if code == 0 and out:
        # Find the default generator (marked with *)
        for line in out.split('\n'):
            if '*' in line and 'Visual Studio' in line:
                # Extract generator name (e.g., "Visual Studio 18 2026")
                parts = line.split('=')[0].strip()
                # Remove the * marker
                gen = parts.replace('*', '').strip()
                if gen:
                    return gen
    
    # Fallback: check common VS paths
    vs_paths = [
        ("Visual Studio 18 2026", Path("C:\\Program Files\\Microsoft Visual Studio\\2026\\Community")),
        ("Visual Studio 18 2026", Path("C:\\Program Files\\Microsoft Visual Studio\\2026\\Professional")),
        ("Visual Studio 17 2022", Path("C:\\Program Files\\Microsoft Visual Studio\\2022\\Community")),
        ("Visual Studio 17 2022", Path("C:\\Program Files\\Microsoft Visual Studio\\2022\\Professional")),
        ("Visual Studio 16 2019", Path("C:\\Program Files (x86)\\Microsoft Visual Studio\\2019\\Community")),
    ]
    
    for gen, p in vs_paths:
        if p.exists():
            return gen
    
    return None

def find_local_ffmpeg():
    """Find FFmpeg in common locations
    
    Returns FFmpeg root directory with lib/include subdirectories
    """
    # 1. Check project-local ffmpeg-win directory (recommended)
    project_ffmpeg = PROJECT_DIR / "ffmpeg-win"
    if project_ffmpeg.exists():
        ffmpeg_lib = project_ffmpeg / "lib"
        ffmpeg_include = project_ffmpeg / "include"
        ffmpeg_bin = project_ffmpeg / "bin"
        
        # Check for development files (lib + include)
        if ffmpeg_lib.exists() and ffmpeg_include.exists():
            # Check for any avcodec library
            has_lib = any(ffmpeg_lib.glob("avcodec*")) or any(ffmpeg_lib.glob("libavcodec*"))
            if has_lib:
                return project_ffmpeg
        
        # Check for shared libraries (bin only)
        if ffmpeg_bin.exists() and any(ffmpeg_bin.glob("avcodec*.dll")):
            return project_ffmpeg
    
    # 2. Check PATH
    code, out, err = run("where", ["ffmpeg"], capture=True)
    if code == 0 and out:
        ffmpeg_exe = Path(out.strip().split('\n')[0])
        ffmpeg_bin = ffmpeg_exe.parent
        ffmpeg_dir = ffmpeg_bin.parent
        
        # Check for shared libraries
        if ffmpeg_bin.exists() and any(ffmpeg_bin.glob("avcodec*.dll")):
            return ffmpeg_dir
    
    # 3. Check common install locations
    common_paths = [
        Path("C:\\ffmpeg"),
        Path("C:\\Program Files\\ffmpeg"),
        Path("C:\\Program Files (x86)\\ffmpeg"),
        Path.home() / "ffmpeg",
        Path.home() / "scoop" / "apps" / "ffmpeg" / "current",
        Path.home() / "AppData" / "Local" / "ffmpeg",
    ]
    
    for p in common_paths:
        if p.exists():
            ffmpeg_lib = p / "lib"
            ffmpeg_include = p / "include"
            ffmpeg_bin = p / "bin"
            
            # Prefer development files
            if ffmpeg_lib.exists() and ffmpeg_include.exists():
                has_lib = any(ffmpeg_lib.glob("avcodec*")) or any(ffmpeg_lib.glob("libavcodec*"))
                if has_lib:
                    return p
            
            # Fallback to shared libraries
            if ffmpeg_bin.exists() and any(ffmpeg_bin.glob("avcodec*.dll")):
                return p
    
    return None

def build_cpp():
    """Build C++ audio core with Visual Studio"""
    step("CPP", "Building C++ audio core...")
    
    # Detect Visual Studio (prefer MSVC on Windows)
    generator = detect_vs_generator()
    
    if not generator:
        # Check if MinGW is available as fallback
        if has_cmd("gcc"):
            warn("Visual Studio not found, using MinGW as fallback")
            generator = "MinGW Makefiles"
        else:
            result(False, "No C++ compiler found (need Visual Studio or MinGW)")
            return False
    
    substep(f"Using generator: {generator}")
    
    cpp_build = CPP_DIR / "build"
    if cpp_build.exists():
        shutil.rmtree(cpp_build)
    cpp_build.mkdir(parents=True)
    
    # Find FFmpeg (auto-detect project-local or system)
    ffmpeg_dir = None
    use_ffmpeg = args.ffmpeg  # User can force enable/disable
    
    # Auto-detect if not explicitly set
    ffmpeg_dir = find_local_ffmpeg()
    
    if ffmpeg_dir:
        ffmpeg_bin = ffmpeg_dir / "bin"
        ffmpeg_lib = ffmpeg_dir / "lib"
        ffmpeg_include = ffmpeg_dir / "include"
        
        # Verify required files exist
        if ffmpeg_bin.exists() and any(ffmpeg_bin.glob("avcodec*.dll")):
            substep(f"Found FFmpeg: {ffmpeg_dir}")
            if not args.ffmpeg:  # Auto-enable if found
                use_ffmpeg = True
        else:
            warn("FFmpeg bin directory missing or no DLLs found")
            ffmpeg_dir = None
    elif args.ffmpeg:
        warn("FFmpeg not found. Download to 'ffmpeg/' directory or use --ffmpeg-path")
    
    # Configure CMake
    substep("Configuring CMake...")
    cmake_args = [
        "..",
        "-G", generator,
        "-DCMAKE_BUILD_TYPE=Release",
        "-DUSE_AUDIOCORE=ON",
    ]
    
    if use_ffmpeg and ffmpeg_dir:
        cmake_args.append("-DUSE_FFMPEG=ON")
        ffmpeg_lib_dir = ffmpeg_dir / "lib"
        ffmpeg_include_dir = ffmpeg_dir / "include"
        
        if ffmpeg_lib_dir.exists() and ffmpeg_include_dir.exists():
            cmake_args.extend([
                f"-DFFMPEG_LIBRARY_DIR={ffmpeg_lib_dir}",
                f"-DFFMPEG_INCLUDE_DIR={ffmpeg_include_dir}",
            ])
            substep("FFmpeg paths configured")
        else:
            warn("FFmpeg lib/include directories not found")
            cmake_args.append("-DUSE_FFMPEG=OFF")
    else:
        cmake_args.append("-DUSE_FFMPEG=OFF")
    
    # Add -A x64 for Visual Studio generators
    if generator.startswith("Visual Studio"):
        cmake_args.extend(["-A", "x64"])
    
    code, out, err = run("cmake", cmake_args, cwd=cpp_build)
    if code != 0:
        result(False, "CMake configuration failed")
        return False
    
    # Build
    jobs = args.jobs or min(4, os.cpu_count() or 2)
    substep(f"Compiling (j={jobs})...")
    
    build_args = ["--build", ".", "--config", "Release", "--parallel", str(jobs)]
    code, out, err = run("cmake", build_args, cwd=cpp_build)
    if code != 0:
        result(False, "C++ build failed")
        return False
    
    # Copy FFmpeg DLLs to build output if using FFmpeg
    if ffmpeg_dir and use_ffmpeg:
        ffmpeg_bin = ffmpeg_dir / "bin"
        output_dir = cpp_build / "Release"
        for dll in ffmpeg_bin.glob("*.dll"):
            if dll.name.startswith("av") or dll.name.startswith("sw"):
                shutil.copy(dll, output_dir / dll.name)
                substep(f"Copied {dll.name}")
    
    # Check output
    dll_path = cpp_build / "Release" / "ArchoeraCore.dll"
    if dll_path.exists():
        result(True, f"C++ core DLL: {mb(dll_path)} MB")
        return True
    else:
        warn("C++ core DLL not found (optional)")
        return True

def build_rust():
    """Build Rust downloader"""
    step("RUST", "Building Rust downloader...")
    
    if not has_cmd("cargo"):
        skip("Cargo not found (optional component)")
        return True
    
    jobs = args.jobs or min(4, os.cpu_count() or 2)
    substep(f"Compiling (j={jobs})...")
    
    env = {**os.environ, "RUSTFLAGS": "-C link-args=/STACK:8388608"}
    code, out, err = run("cargo", ["build", "--release", "-j", str(jobs)], cwd=RUST_DIR)
    if code != 0:
        result(False, "Rust compilation failed")
        return False
    
    dll_path = RUST_DIR / "target" / "release" / "rust_downloader.dll"
    if dll_path.exists():
        result(True, f"Rust downloader DLL: {mb(dll_path)} MB")
        return True
    else:
        warn("Rust DLL not found (optional)")
        return True

def build_flutter():
    """Build Flutter Windows app"""
    step("FLUTTER", "Building Flutter Windows app...")
    
    if not has_cmd("flutter"):
        result(False, "Flutter not found")
        return False
    
    # Get dependencies
    substep("Getting Flutter dependencies...")
    code, out, err = run("flutter", ["pub", "get"], cwd=FLUTTER_DIR)
    if code != 0:
        result(False, "Flutter pub get failed")
        return False
    
    # Generate app icons
    substep("Generating app icons...")
    icons_config = FLUTTER_DIR / "pubspec.yaml"
    if icons_config.exists():
        code, out, err = run("dart", ["run", "flutter_launcher_icons"], cwd=FLUTTER_DIR, capture=True)
        if code == 0:
            substep("App icons generated successfully")
        else:
            warn("Icon generation skipped (flutter_launcher_icons may need configuration)")
    else:
        warn("pubspec.yaml not found for icon generation")
    
    # Build
    build_config = "debug" if args.debug else "release"
    substep(f"Building Windows ({build_config})...")
    
    flutter_args = ["build", "windows"]
    flutter_args.append("--release" if not args.debug else "--debug")
    
    code, out, err = run("flutter", flutter_args, cwd=FLUTTER_DIR)
    if code != 0:
        result(False, "Flutter build failed")
        return False
    
    exe_path = FLUTTER_DIR / "build" / "windows" / "x64" / "runner" / build_config / "archoera_music.exe"
    if exe_path.exists():
        result(True, f"Flutter app: {mb(exe_path)} MB")
        return True
    else:
        result(False, "Flutter EXE not found")
        return False

def build_sea():
    """Build Node.js SEA executable"""
    step("SEA", "Building Node.js SEA executable...")
    
    bundle_path = API_DIR / "bundle" / "archoera-api.mjs"
    if not bundle_path.exists():
        result(False, "API bundle not found - run 'api' build first")
        return None
    
    # Check Node.js version
    node_ver = int(sys.version_info.major) if hasattr(sys, 'version_info') else 18
    # Actually check Node.js version
    code, out, err = run("node", ["-v"], capture=True)
    if code == 0:
        node_ver_str = out.strip().lstrip('v').split('.')[0]
        node_ver = int(node_ver_str)
    
    if node_ver < 20:
        skip(f"Node.js SEA requires v20+ (found: v{node_ver})")
        return None
    
    sea_dir = API_DIR / "sea"
    if sea_dir.exists():
        shutil.rmtree(sea_dir)
    sea_dir.mkdir(parents=True)
    
    # Write SEA config
    import json
    sea_config = {
        "main": "bundle/archoera-api.mjs",
        "output": "sea/sea-prep.blob",
        "disableExperimentalSEAWarning": True,
        "useSnapshot": False,
        "useCodeCache": True,
    }
    (sea_dir / "sea-config.json").write_text(json.dumps(sea_config, indent=2))
    
    # Generate blob
    substep("Generating SEA blob...")
    code, out, err = run("node", ["--experimental-sea-config", str(sea_dir / "sea-config.json")], cwd=API_DIR)
    if code != 0:
        warn("SEA blob generation failed")
        return None
    
    # Create SEA executable
    substep("Creating SEA executable...")
    node_exe = Path(sys.executable).parent / "node.exe"
    if not node_exe.exists():
        # Find node.exe from PATH
        code, out, err = run("where", ["node"], capture=True)
        if code == 0:
            node_exe = Path(out.strip().split('\n')[0])
    
    sea_exe = sea_dir / "archoera-api.exe"
    if node_exe.exists():
        shutil.copy(node_exe, sea_exe)
    
    # Remove signature
    run("signtool", ["remove", "/s", str(sea_exe)], capture=True)
    
    # Inject blob
    blob_path = sea_dir / "sea-prep.blob"
    code, out, err = run("npx", [
        "postject", str(sea_exe), "NODE_SEA_BLOB", str(blob_path),
        "--sentinel-fuse", "NODE_SEA_FUSE_fce680ab2cc467b6e072b8b5df1996b2"
    ], cwd=API_DIR)
    
    if sea_exe.exists():
        result(True, f"SEA executable: {mb(sea_exe)} MB")
        return sea_exe
    else:
        warn("SEA build failed")
        return None

def copy_recursive(src, dst):
    """Copy directory recursively"""
    if src.is_dir():
        dst.mkdir(parents=True, exist_ok=True)
        for item in src.iterdir():
            copy_recursive(item, dst / item.name)
    else:
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src, dst)

def dir_size(dir_path):
    """Get total directory size"""
    total = 0
    try:
        for p in dir_path.rglob("*"):
            if p.is_file():
                total += p.stat().st_size
    except:
        pass
    return total

def package():
    """Package self-contained release"""
    step("PACKAGE", "Packaging self-contained release...")
    
    build_config = "debug" if args.debug else "release"
    flutter_build_path = FLUTTER_DIR / "build" / "windows" / "x64" / "runner" / build_config
    flutter_exe = flutter_build_path / "archoera_music.exe"
    api_bundle = API_DIR / "bundle" / "archoera-api.mjs"
    
    if not flutter_exe.exists():
        result(False, f"Flutter EXE not found: {flutter_exe}")
        return False
    if not api_bundle.exists():
        result(False, f"API bundle not found: {api_bundle}")
        return False
    
    # Clean output
    if RELEASE_DIR.exists():
        shutil.rmtree(RELEASE_DIR)
    RELEASE_DIR.mkdir(parents=True)
    
    # 1. Copy Flutter app
    substep("Copying Flutter app...")
    copy_recursive(flutter_build_path, RELEASE_DIR)
    
    # 2. Prepare API directory
    api_out_dir = RELEASE_DIR / "api"
    api_out_dir.mkdir(parents=True)
    
    # 3. API runtime
    sea_exe_path = None
    api_mode = "bundled node.exe + mjs"
    
    if args.sea:
        sea_exe_path = build_sea()
    
    if sea_exe_path and sea_exe_path.exists():
        substep("Using SEA self-contained API executable...")
        shutil.copy(sea_exe_path, api_out_dir / "archoera-api.exe")
        api_mode = "SEA (self-contained exe)"
    else:
        substep("Bundling Node.js runtime...")
        # Find node.exe
        code, out, err = run("where", ["node"], capture=True)
        if code == 0:
            node_exe = Path(out.strip().split('\n')[0])
            shutil.copy(node_exe, api_out_dir / "node.exe")
            substep(f"Node.js runtime bundled: {mb(api_out_dir / 'node.exe')} MB")
        else:
            warn("node.exe not found - user will need Node.js installed")
        
        # Copy API bundle
        shutil.copy(api_bundle, api_out_dir / api_bundle.name)
    
    # 4. Copy API node_modules (not needed for SEA)
    if not sea_exe_path or not sea_exe_path.exists():
        substep("Copying API runtime dependencies...")
        nm_dir = API_DIR / "node_modules"
        if nm_dir.exists():
            run("npm", ["prune", "--production"], cwd=API_DIR, capture=True)
            copy_recursive(nm_dir, api_out_dir / "node_modules")
    
    # 5. Copy optional native DLLs
    cpp_dll = CPP_DIR / "build" / "Release" / "ArchoeraCore.dll"
    rust_dll = RUST_DIR / "target" / "release" / "rust_downloader.dll"
    
    if cpp_dll.exists():
        shutil.copy(cpp_dll, RELEASE_DIR / "ArchoeraCore.dll")
        substep("C++ core DLL included")
    if rust_dll.exists():
        shutil.copy(rust_dll, RELEASE_DIR / "rust_downloader.dll")
        substep("Rust downloader DLL included")
    
    # 6. Version info
    version_info = f"{APP_NAME} - Build Information\r\n"
    version_info += "=" * 40 + "\r\n"
    version_info += f"Build Date:  {time.strftime('%Y-%m-%d %H:%M:%S')}\r\n"
    version_info += f"Version:     {APP_VERSION}\r\n"
    version_info += f"Platform:    Windows x64\r\n"
    version_info += f"Config:      {build_config}\r\n"
    version_info += f"API Mode:    {api_mode}\r\n"
    version_info += "\r\n"
    version_info += "Components:\r\n"
    version_info += "  * Flutter Frontend:  archoera_music.exe (main entry)\r\n"
    version_info += "  * Node.js API:       api\\ (auto-started by Flutter app)\r\n"
    version_info += "  * Audio Engine:      media_kit (FFmpeg-based)\r\n"
    version_info += "\r\n"
    version_info += "Usage:\r\n"
    version_info += "  Double-click archoera_music.exe to launch.\r\n"
    version_info += "  The backend API server starts automatically.\r\n"
    if cpp_dll.exists():
        version_info += "  * C++ Core:         ArchoeraCore.dll\r\n"
    if rust_dll.exists():
        version_info += "  * Rust Downloader:  rust_downloader.dll\r\n"
    
    (RELEASE_DIR / "VERSION.txt").write_text(version_info)
    
    # 7. Summary
    file_count = sum(1 for _ in RELEASE_DIR.rglob("*") if _.is_file())
    total_mb = round(dir_size(RELEASE_DIR) / (1024 * 1024), 1)
    
    print()
    print("  [INFO] Self-Contained Package Summary")
    print("  [INFO] ----------------------------------------")
    print(f"  [INFO] Entry:    archoera_music.exe")
    print(f"  [INFO] API:      {api_mode}")
    print(f"  [INFO] Files:    {file_count} files")
    print(f"  [INFO] Size:     {total_mb} MB")
    
    result(True, f"Output: {RELEASE_DIR}")
    print("  [INFO] Just double-click archoera_music.exe to run!")
    return True

def clean():
    """Clean build artifacts"""
    step("CLEAN", "Cleaning build artifacts...")
    
    dirs_to_clean = [
        CPP_DIR / "build",
        RUST_DIR / "target",
        API_DIR / "dist",
        API_DIR / "bundle",
        API_DIR / "sea",
        FLUTTER_DIR / "build",
        FLUTTER_DIR / ".dart_tool",
        BUILD_DIR,
    ]
    
    for d in dirs_to_clean:
        if d.exists():
            substep(f"Removing: {d.relative_to(ROOT)}")
            shutil.rmtree(d)
    
    result(True, "Clean completed")

def show_dev():
    """Show development mode instructions"""
    step("DEV", "Starting development mode...")
    print()
    print("  [INFO] Terminal 1 (API):")
    print("         cd nodejs_api && npm run dev")
    print()
    print("  [INFO] Terminal 2 (Flutter):")
    print("         cd flutter_frontend && flutter run -d windows")
    print()

def setup():
    """Check prerequisites and install dependencies"""
    step("SETUP", "Checking prerequisites...")
    
    prereqs = [
        ("Node.js", "node"),
        ("npm", "npm"),
        ("Flutter", "flutter"),
        ("CMake", "cmake"),
        ("Cargo", "cargo"),
    ]
    
    missing = []
    for name, cmd in prereqs:
        if has_cmd(cmd):
            code, out, err = run(cmd, ["--version"], capture=True)
            ver = out.strip().split('\n')[0] if out.strip() else "ok"
            result(True, f"{name}: {ver}")
        else:
            result(False, f"{name}: not found")
            missing.append(name)
    
    # Check Visual Studio
    vs_gen = detect_vs_generator()
    if vs_gen:
        result(True, f"Visual Studio: {vs_gen}")
    else:
        result(False, "Visual Studio Build Tools: not found")
        missing.append("Visual Studio Build Tools")
    
    if missing:
        print()
        print(f"  [ERROR] Missing: {', '.join(missing)}")
        print("  [WARN] Install guide:")
        print("         Node.js:   https://nodejs.org/")
        print("         Flutter:   https://flutter.dev/")
        print("         Rust:      https://rustup.rs/")
        print("         VS Build:  https://visualstudio.microsoft.com/visual-cpp-build-tools/")
        return False
    
    # Install dependencies
    step("DEPS", "Installing dependencies...")
    substep("Installing API dependencies...")
    run("npm", ["install", "--prefer-offline", "--no-audit"], cwd=API_DIR)
    substep("Installing Flutter dependencies...")
    run("flutter", ["pub", "get"], cwd=FLUTTER_DIR)
    result(True, "Dependencies installed")
    return True

def show_help():
    """Show help message"""
    print()
    print("  [INFO] Usage: python build.py [Command] [Options]")
    print()
    print("  [INFO] Commands:")
    print("         all       Build all components and package (default)")
    print("         api       Build only Node.js API service")
    print("         flutter   Build only Flutter Windows app")
    print("         rust      Build only Rust downloader")
    print("         cpp       Build only C++ audio core")
    print("         package   Package release (assumes builds are done)")
    print("         clean     Remove all build artifacts")
    print("         dev       Show development mode instructions")
    print("         setup     Check prerequisites and install dependencies")
    print("         help      Show this help")
    print()
    print("  [INFO] Options:")
    print("         --skip-rust       Skip Rust downloader build")
    print("         --skip-cpp        Skip C++ core build")
    print("         --skip-flutter    Skip Flutter build")
    print("         --skip-api        Skip API build")
    print("         --debug           Build debug configuration")
    print("         --sea             Build Node.js SEA self-contained exe")
    print("         --jobs N          Parallel jobs (default: 4)")
    print("         --verbose, -v     Show detailed build output")
    print()
    print("  [INFO] Package modes:")
    print("         Default:  Bundles node.exe + archoera-api.mjs in api/")
    print("                   No Node.js install needed, user just runs archoera_music.exe")
    print("         --sea:    Creates self-contained archoera-api.exe (Node.js 20+)")
    print("                   Single exe with embedded runtime, no external deps")
    print()
    print("  [INFO] Examples:")
    print("         python build.py                          # Full build + package")
    print("         python build.py all --sea                # Full build with SEA exe")
    print("         python build.py all --skip-cpp --skip-rust")
    print("         python build.py api                      # Build API only")
    print("         python build.py clean                    # Clean everything")
    print()

# ==============================================================================
# Main
# ==============================================================================

if __name__ == "__main__":
    # Parse arguments
    parser = argparse.ArgumentParser(description=f"{APP_NAME} Build Script")
    parser.add_argument("command", nargs="?", default="all",
                        choices=["all", "api", "flutter", "rust", "cpp", "package", "clean", "dev", "setup", "help"])
    parser.add_argument("--skip-rust", action="store_true")
    parser.add_argument("--skip-cpp", action="store_true")
    parser.add_argument("--skip-flutter", action="store_true")
    parser.add_argument("--skip-api", action="store_true")
    parser.add_argument("--debug", action="store_true")
    parser.add_argument("--sea", action="store_true")
    parser.add_argument("--ffmpeg", action="store_true", help="Use FFmpeg for AudioCore")
    parser.add_argument("--ffmpeg-path", type=str, help="FFmpeg installation path (e.g. C:\\ffmpeg)")
    parser.add_argument("--jobs", type=int, default=0)
    parser.add_argument("--verbose", "-v", action="store_true")
    
    args = parser.parse_args()
    
    if args.jobs == 0:
        args.jobs = min(4, os.cpu_count() or 2)
    
    start_time = time.time()
    success = True
    
    banner()
    
    if args.command == "help":
        show_help()
        sys.exit(0)
    
    if args.command == "all":
        if not args.skip_api:
            if not build_api():
                success = False
        if not args.skip_cpp:
            if not build_cpp():
                success = False
        if not args.skip_rust:
            if not build_rust():
                success = False
        if not args.skip_flutter:
            if not build_flutter():
                success = False
        if success:
            if not package():
                success = False
        else:
            print()
            print("  [WARN] Packaging skipped due to build errors")
    
    elif args.command == "api":
        success = build_api()
    elif args.command == "cpp":
        success = build_cpp()
    elif args.command == "rust":
        success = build_rust()
    elif args.command == "flutter":
        success = build_flutter()
    elif args.command == "package":
        success = package()
    elif args.command == "clean":
        clean()
    elif args.command == "dev":
        show_dev()
    elif args.command == "setup":
        success = setup()
    
    elapsed = round(time.time() - start_time, 1)
    
    if args.command not in ["help", "dev", "clean"]:
        print()
        if success and error_count == 0:
            print(f"  [INFO] Build succeeded ({elapsed}s)")
        else:
            print(f"  [ERROR] Build failed ({elapsed}s)")
        if warning_count > 0:
            print(f"       [WARN] {warning_count} warning(s)")
        if error_count > 0:
            print(f"       [ERROR] {error_count} error(s)")
        print()
    elif args.command == "clean":
        print()
        print(f"  [INFO] Clean completed ({elapsed}s)")
        print()
    
    sys.exit(0 if success else 1)