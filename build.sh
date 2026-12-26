#!/usr/bin/env bash
# =============================================================================
# Archoera Music Player - Unified Build Script (Bash)
# Supports: Linux, macOS, Windows (WSL/Git Bash)
# =============================================================================
set -euo pipefail

# ─── Constants ───────────────────────────────────────────────────────────────
APP_NAME="Archoera Music"
APP_VERSION="1.1.0"
API_PORT=10721
ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"

# ─── Color helpers ───────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;34m'; GRAY='\033[0;90m'; NC='\033[0m'

log_step()   { echo -e "\n  $1 ${CYAN}$2${NC}"; }
log_sub()    { echo -e "     ${GRAY}$1${NC}"; }
log_ok()     { echo -e "     ${GREEN}[OK]${NC} $1"; }
log_fail()   { echo -e "     ${RED}[FAIL]${NC} $1"; }
log_warn()   { echo -e "     ${YELLOW}[WARN]${NC} $1"; }

# ─── Detect OS ───────────────────────────────────────────────────────────────
detect_os() {
    case "$(uname -s)" in
        Linux*)     OS="Linux";;
        Darwin*)    OS="macOS";;
        MINGW*|MSYS*|CYGWIN*) OS="Windows";;
        *)          OS="Unknown";;
    esac
}

# ─── Parse arguments ─────────────────────────────────────────────────────────
COMMAND="${1:-all}"
shift 2>/dev/null || true

SKIP_API=false; SKIP_FLUTTER=false; SKIP_RUST=false; SKIP_CPP=false
VERBOSE=false; RELEASE=true; USE_SEA=false

for arg in "$@"; do
    case "$arg" in
        --skip-api)     SKIP_API=true ;;
        --skip-flutter) SKIP_FLUTTER=true ;;
        --skip-rust)    SKIP_RUST=true ;;
        --skip-cpp)     SKIP_CPP=true ;;
        --debug)        RELEASE=false ;;
        --sea)          USE_SEA=true ;;
        --verbose|-v)   VERBOSE=true ;;
        --help|-h)      COMMAND="help" ;;
    esac
done

# ─── Paths ───────────────────────────────────────────────────────────────────
API_DIR="$ROOT_DIR/nodejs_api"
FLUTTER_DIR="$ROOT_DIR/flutter_frontend"
RUST_DIR="$ROOT_DIR/rust_downloader"
CPP_DIR="$ROOT_DIR/core_cpp"
BUILD_DIR="$ROOT_DIR/buildx"
RELEASE_DIR="$BUILD_DIR/release"

# ─── Parallel jobs ───────────────────────────────────────────────────────────
JOBS=$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)
JOBS=$((JOBS > 2 ? 2 : JOBS))

# ═══════════════════════════════════════════════════════════════════════════
# Build: API
# ═══════════════════════════════════════════════════════════════════════════
build_api() {
    log_step "🎵" "Building Node.js API service..."
    cd "$API_DIR"

    if [ ! -d "node_modules" ]; then
        log_sub "Installing dependencies..."
        npm install --prefer-offline --no-audit || { log_fail "npm install failed"; return 1; }
    fi

    log_sub "Compiling TypeScript..."
    npm run build || { log_fail "TypeScript compilation failed"; return 1; }

    log_sub "Bundling with esbuild..."
    npm run bundle || { log_fail "esbuild bundle failed"; return 1; }

    if [ -f "bundle/archoera-api.mjs" ]; then
        local size=$(du -m "bundle/archoera-api.mjs" 2>/dev/null | cut -f1)
        log_ok "API bundle: ${size} MB"
        return 0
    else
        log_fail "API bundle not found"
        return 1
    fi
}

# ═══════════════════════════════════════════════════════════════════════════
# Build: C++ Core
# ═══════════════════════════════════════════════════════════════════════════
build_cpp() {
    log_step "⚙️" "Building C++ audio core..."
    cd "$CPP_DIR"

    rm -rf build && mkdir -p build && cd build

    local generator="Unix Makefiles"
    if command -v ninja &>/dev/null; then
        generator="Ninja"
    fi
    log_sub "Using generator: $generator"

    log_sub "Configuring CMake..."
    cmake .. \
        -DCMAKE_BUILD_TYPE=Release \
        -DUSE_AUDIOCORE=ON \
        -DUSE_FFMPEG=OFF \
        -G "$generator" || { log_fail "CMake configuration failed"; return 1; }

    log_sub "Compiling (j=$JOBS)..."
    cmake --build . --config Release --parallel "$JOBS" || { log_fail "C++ build failed"; return 1; }

    local found=false
    for lib in libarchoera_core.so libarchoera_core.dylib archoera_core.dll; do
        if [ -f "$lib" ]; then
            log_ok "C++ core library: $lib"
            found=true
            break
        fi
    done
    if [ "$found" = false ]; then
        log_warn "C++ core library not found (optional component)"
    fi
    return 0
}

# ═══════════════════════════════════════════════════════════════════════════
# Build: Rust Downloader
# ═══════════════════════════════════════════════════════════════════════════
build_rust() {
    log_step "🦀" "Building Rust downloader..."

    if ! command -v cargo &>/dev/null; then
        log_warn "Cargo not found (optional component)"
        return 0
    fi

    cd "$RUST_DIR"
    log_sub "Compiling (j=$JOBS)..."
    cargo build --release -j "$JOBS" || { log_fail "Rust compilation failed"; return 1; }

    local found=false
    for lib in target/release/librust_downloader.so target/release/librust_downloader.dylib target/release/rust_downloader.dll; do
        if [ -f "$lib" ]; then
            log_ok "Rust downloader: $(basename $lib)"
            found=true
            break
        fi
    done
    if [ "$found" = false ]; then
        log_warn "Rust library not found (optional component)"
    fi
    return 0
}

# ═══════════════════════════════════════════════════════════════════════════
# Build: Flutter
# ═══════════════════════════════════════════════════════════════════════════
build_flutter() {
    log_step "🦋" "Building Flutter frontend..."

    if ! command -v flutter &>/dev/null; then
        log_fail "Flutter not found"
        return 1
    fi

    cd "$FLUTTER_DIR"

    log_sub "Getting Flutter dependencies..."
    flutter pub get || { log_fail "Flutter pub get failed"; return 1; }

    local build_flag="--release"
    if [ "$RELEASE" = false ]; then
        build_flag="--debug"
    fi

    case "$OS" in
        Linux)
            log_sub "Building for Linux..."
            flutter build linux $build_flag || { log_fail "Flutter Linux build failed"; return 1; }
            ;;
        macOS)
            log_sub "Building for macOS..."
            flutter build macos $build_flag || { log_fail "Flutter macOS build failed"; return 1; }
            ;;
        Windows)
            log_sub "Building for Windows..."
            flutter build windows $build_flag || { log_fail "Flutter Windows build failed"; return 1; }
            ;;
        *)
            log_warn "Unknown platform, building web..."
            flutter build web $build_flag || { log_fail "Flutter web build failed"; return 1; }
            ;;
    esac

    log_ok "Flutter frontend built successfully"
    return 0
}

# ═══════════════════════════════════════════════════════════════════════════
# Package - Self-contained release
#   User just runs the Flutter app, backend starts automatically
# ═══════════════════════════════════════════════════════════════════════════
package() {
    log_step "📦" "Packaging self-contained release..."

    rm -rf "$RELEASE_DIR" && mkdir -p "$RELEASE_DIR"

    # ── 1. Copy Flutter bundle ──
    local flutter_src=""
    case "$OS" in
        Linux)   flutter_src="$FLUTTER_DIR/build/linux/x64/release/bundle" ;;
        macOS)   flutter_src="$FLUTTER_DIR/build/macos/Build/Products/Release" ;;
        Windows) flutter_src="$FLUTTER_DIR/build/windows/x64/runner/release" ;;
    esac

    if [ -d "$flutter_src" ]; then
        log_sub "Copying Flutter app..."
        cp -r "$flutter_src/"* "$RELEASE_DIR/" 2>/dev/null || true
    else
        log_fail "Flutter build output not found: $flutter_src"
        return 1
    fi

    # ── 2. Prepare API directory ──
    mkdir -p "$RELEASE_DIR/api"

    # ── 3. API runtime: bundled node + mjs ──
    local api_mode="bundled node + mjs"

    # Bundle Node.js binary
    log_sub "Bundling Node.js runtime..."
    local node_bin=$(command -v node 2>/dev/null || true)
    if [ -n "$node_bin" ]; then
        cp "$node_bin" "$RELEASE_DIR/api/node" 2>/dev/null && chmod +x "$RELEASE_DIR/api/node"
        api_mode="bundled node + mjs"
    else
        log_warn "Node binary not found - user will need Node.js installed"
        api_mode="system node + mjs"
    fi

    # Copy API bundle
    if [ -f "$API_DIR/bundle/archoera-api.mjs" ]; then
        cp "$API_DIR/bundle/archoera-api.mjs" "$RELEASE_DIR/api/"
    elif [ -d "$API_DIR/dist" ]; then
        cp -r "$API_DIR/dist/"* "$RELEASE_DIR/api/"
    else
        log_fail "API build output not found"
        return 1
    fi

    # ── 4. Copy API node_modules ──
    if [ -d "$API_DIR/node_modules" ]; then
        log_sub "Copying API runtime dependencies..."
        cp -r "$API_DIR/node_modules" "$RELEASE_DIR/api/"
    fi

    # ── 5. Copy optional native libraries ──
    case "$OS" in
        Linux|macOS)
            find "$CPP_DIR/build" -name "libarchoera_core.*" -exec cp {} "$RELEASE_DIR/" \; 2>/dev/null && log_sub "C++ core included"
            find "$RUST_DIR/target/release" -name "librust_downloader.*" -exec cp {} "$RELEASE_DIR/" \; 2>/dev/null && log_sub "Rust downloader included"
            ;;
        Windows)
            [ -f "$CPP_DIR/build/Release/archoera_core.dll" ] && cp "$CPP_DIR/build/Release/archoera_core.dll" "$RELEASE_DIR/" && log_sub "C++ core included"
            [ -f "$RUST_DIR/target/release/rust_downloader.dll" ] && cp "$RUST_DIR/target/release/rust_downloader.dll" "$RELEASE_DIR/" && log_sub "Rust downloader included"
            ;;
    esac

    # ── 6. Create startup script (convenience, not required - Flutter auto-starts API) ──
    case "$OS" in
        Linux|macOS)
            cat > "$RELEASE_DIR/start.sh" << 'LAUNCHER'
#!/usr/bin/env bash
cd "$(dirname "$0")"
echo "[INFO] Starting Archoera Music..."
if [ -f "api/node" ]; then
    echo "[INFO] Using bundled Node.js runtime"
fi
exec ./archoera_music
LAUNCHER
            chmod +x "$RELEASE_DIR/start.sh"
            ;;
    esac

    # ── 7. Version info ──
    cat > "$RELEASE_DIR/VERSION.txt" << EOF
$APP_NAME - Build Information
===================================
Build Date:  $(date '+%Y-%m-%d %H:%M:%S')
Version:     $APP_VERSION
Platform:    $OS
API Mode:    $api_mode

Components:
  - Flutter Frontend:  archoera_music (main entry)
  - Node.js API:       api/ (auto-started by Flutter app)
  - Audio Engine:      media_kit (FFmpeg-based)

Usage:
  Just run archoera_music (or ./start.sh on Linux/macOS).
  The backend API server starts automatically.
EOF

    # ── 8. Summary ──
    local file_count=$(find "$RELEASE_DIR" -type f | wc -l)
    local total_size=$(du -sm "$RELEASE_DIR" 2>/dev/null | cut -f1)
    log_ok "Package: $file_count files, ${total_size} MB"
    log_ok "Output: $RELEASE_DIR"
    echo ""
    echo -e "  ${CYAN}Just run archoera_music to start the app!${NC}"
    return 0
}

# ═══════════════════════════════════════════════════════════════════════════
# Clean
# ═══════════════════════════════════════════════════════════════════════════
clean() {
    log_step "🧹" "Cleaning build artifacts..."

    rm -rf "$CPP_DIR/build"
    rm -rf "$RUST_DIR/target"
    rm -rf "$API_DIR/dist"
    rm -rf "$API_DIR/bundle"
    rm -rf "$API_DIR/sea"
    rm -rf "$FLUTTER_DIR/build"
    rm -rf "$FLUTTER_DIR/.dart_tool"
    rm -rf "$BUILD_DIR"

    log_ok "Clean completed"
}

# ═══════════════════════════════════════════════════════════════════════════
# Setup
# ═══════════════════════════════════════════════════════════════════════════
setup() {
    log_step "🔧" "Checking prerequisites..."

    local missing=()

    for cmd in node npm cmake; do
        if command -v "$cmd" &>/dev/null; then
            local ver=$($cmd --version 2>/dev/null | head -1)
            log_ok "$cmd: $ver"
        else
            log_fail "$cmd: not found"
            missing+=("$cmd")
        fi
    done

    if command -v flutter &>/dev/null; then
        log_ok "flutter: $(flutter --version 2>/dev/null | head -1)"
    else
        log_warn "flutter: not found (required for frontend build)"
    fi

    if command -v cargo &>/dev/null; then
        log_ok "cargo: $(cargo --version 2>/dev/null)"
    else
        log_warn "cargo: not found (optional for Rust downloader)"
    fi

    if [ ${#missing[@]} -gt 0 ]; then
        log_fail "Missing required tools: ${missing[*]}"
        return 1
    fi

    log_step "📦" "Installing dependencies..."
    log_sub "Installing API dependencies..."
    cd "$API_DIR" && npm install --prefer-offline --no-audit
    log_sub "Installing Flutter dependencies..."
    cd "$FLUTTER_DIR" && flutter pub get
    log_ok "Dependencies installed"
    return 0
}

# ═══════════════════════════════════════════════════════════════════════════
# Dev
# ═══════════════════════════════════════════════════════════════════════════
dev() {
    log_step "🚀" "Development mode"
    echo ""
    echo -e "  ${CYAN}Terminal 1 (API):${NC}"
    echo -e "    cd nodejs_api && npm run dev"
    echo ""
    echo -e "  ${CYAN}Terminal 2 (Flutter):${NC}"
    case "$OS" in
        Linux)   echo -e "    cd flutter_frontend && flutter run -d linux" ;;
        macOS)   echo -e "    cd flutter_frontend && flutter run -d macos" ;;
        Windows) echo -e "    cd flutter_frontend && flutter run -d windows" ;;
    esac
    echo ""
}

# ═══════════════════════════════════════════════════════════════════════════
# Help
# ═══════════════════════════════════════════════════════════════════════════
show_help() {
    echo ""
    echo -e "  ${CYAN}Usage:${NC} ./build.sh [command] [options]"
    echo ""
    echo -e "  ${CYAN}Commands:${NC}"
    echo "    all       Build all components and package (default)"
    echo "    api       Build only Node.js API service"
    echo "    flutter   Build only Flutter frontend"
    echo "    rust      Build only Rust downloader"
    echo "    cpp       Build only C++ audio core"
    echo "    package   Package release (assumes builds are done)"
    echo "    clean     Remove all build artifacts"
    echo "    dev       Show development mode instructions"
    echo "    setup     Check prerequisites and install dependencies"
    echo "    help      Show this help"
    echo ""
    echo -e "  ${CYAN}Options:${NC}"
    echo "    --skip-api       Skip API build"
    echo "    --skip-flutter   Skip Flutter build"
    echo "    --skip-rust      Skip Rust build"
    echo "    --skip-cpp       Skip C++ build"
    echo "    --debug          Build debug configuration"
    echo "    --sea            Build Node.js SEA self-contained exe"
    echo "    --verbose, -v    Show detailed output"
    echo ""
    echo -e "  ${CYAN}Package modes:${NC}"
    echo "    Default:  Bundles node binary + archoera-api.mjs in api/"
    echo "              No Node.js install needed, user just runs the Flutter app"
    echo "    --sea:    Creates self-contained exe (Node.js 20+)"
    echo "              Single binary with embedded runtime"
    echo ""
    echo -e "  ${CYAN}Examples:${NC}"
    echo "    ./build.sh                          # Full build + package"
    echo "    ./build.sh all --skip-cpp --skip-rust"
    echo "    ./build.sh api                      # Build API only"
    echo "    ./build.sh clean                    # Clean everything"
    echo ""
}

# ═══════════════════════════════════════════════════════════════════════════
# Main
# ═══════════════════════════════════════════════════════════════════════════
detect_os

echo ""
echo -e "  ${CYAN}╔══════════════════════════════════════════╗${NC}"
echo -e "  ${CYAN}║                                          ║${NC}"
echo -e "  ${CYAN}║       Archoera Music Builder v$APP_VERSION    ║${NC}"
echo -e "  ${CYAN}║                                          ║${NC}"
echo -e "  ${CYAN}╚══════════════════════════════════════════╝${NC}"
echo ""

START_TIME=$(date +%s)
RESULT=0

case "$COMMAND" in
    all)
        if [ "$SKIP_API" = false ]; then  build_api   || RESULT=1; fi
        if [ "$SKIP_CPP" = false ]; then  build_cpp   || RESULT=1; fi
        if [ "$SKIP_RUST" = false ]; then build_rust  || RESULT=1; fi
        if [ "$SKIP_FLUTTER" = false ]; then build_flutter || RESULT=1; fi
        if [ "$RESULT" = 0 ]; then
            package || RESULT=1
        else
            echo -e "\n  ${YELLOW}[SKIP] Packaging skipped due to build errors${NC}"
        fi
        ;;
    api)     build_api || RESULT=1 ;;
    cpp)     build_cpp || RESULT=1 ;;
    rust)    build_rust || RESULT=1 ;;
    flutter) build_flutter || RESULT=1 ;;
    package) package || RESULT=1 ;;
    clean)   clean ;;
    dev)     dev ;;
    setup)   setup || RESULT=1 ;;
    help|--help|-h) show_help ;;
    *)
        echo -e "  ${RED}Unknown command: $COMMAND${NC}"
        show_help
        RESULT=1
        ;;
esac

END_TIME=$(date +%s)
ELAPSED=$((END_TIME - START_TIME))
MINUTES=$((ELAPSED / 60))
SECONDS=$((ELAPSED % 60))

if [ "$COMMAND" != "help" ] && [ "$COMMAND" != "dev" ] && [ "$COMMAND" != "clean" ]; then
    echo ""
    if [ "$RESULT" = 0 ]; then
        echo -e "  ${GREEN}✅ Build succeeded${NC} (${MINUTES}m${SECONDS}s)"
    else
        echo -e "  ${RED}❌ Build failed${NC} (${MINUTES}m${SECONDS}s)"
    fi
    echo ""
elif [ "$COMMAND" = "clean" ]; then
    echo ""
    echo -e "  ${GREEN}✅ Clean completed${NC} (${MINUTES}m${SECONDS}s)"
    echo ""
fi

exit $RESULT
