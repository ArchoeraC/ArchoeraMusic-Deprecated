#!/bin/bash
# =============================================================================
# FFmpeg Installation Script for Archoera Music Player
# Supports: Ubuntu/Debian, Fedora, Arch Linux, Alpine
# =============================================================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info()    { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warn()    { echo -e "${YELLOW}[WARN]${NC} $1"; }

detect_distro() {
    if [ -f /etc/os-release ]; then
        . /etc/os-release
        DISTRO=$ID
        VERSION=$VERSION_ID
    elif [ -f /etc/redhat-release ]; then
        DISTRO="rhel"
    elif [ -f /etc/arch-release ]; then
        DISTRO="arch"
    elif [ -f /etc/alpine-release ]; then
        DISTRO="alpine"
    else
        DISTRO="unknown"
    fi
    
    log_info "Detected distribution: $DISTRO ($VERSION)"
}

install_ffmpeg_ubuntu() {
    log_info "Installing FFmpeg development packages on Ubuntu/Debian..."
    
    sudo apt update
    sudo apt install -y \
        build-essential \
        cmake \
        pkg-config \
        yasm \
        nasm \
        libavformat-dev \
        libavcodec-dev \
        libavutil-dev \
        libswresample-dev \
        libswscale-dev \
        libavdevice-dev \
        libavfilter-dev \
        ffmpeg
    
    # Verify installation
    verify_installation
}

install_ffmpeg_fedora() {
    log_info "Installing FFmpeg development packages on Fedora/RHEL..."
    
    sudo dnf install -y \
        gcc-c++ \
        cmake \
        pkgconfig \
        yasm \
        nasm \
        ffmpeg-devel \
        ffmpeg-libs \
        ffmpeg
    
    # Verify installation
    verify_installation
}

install_ffmpeg_arch() {
    log_info "Installing FFmpeg development packages on Arch Linux..."
    
    sudo pacman -S --noconfirm \
        base-devel \
        cmake \
        pkg-config \
        yasm \
        nasm \
        ffmpeg \
        gst-plugins-good  # For additional codec support
    
    # Verify installation
    verify_installation
}

install_ffmpeg_alpine() {
    log_info "Installing FFmpeg development packages on Alpine..."
    
    sudo apk add \
        build-base \
        cmake \
        pkgconf \
        yasm \
        nasm \
        ffmpeg-dev \
        ffmpeg-libs \
        ffmpeg
    
    # Verify installation
    verify_installation
}

verify_installation() {
    log_info "Verifying FFmpeg installation..."
    
    local success=true
    
    # Check if libraries exist
    local libs=(
        "libavformat"
        "libavcodec" 
        "libavutil"
        "libswresample"
    )
    
    for lib in "${libs[@]}"; do
        if pkg-config --exists "$lib"; then
            VERSION=$(pkg-config --modversion "$lib")
            log_success "✓ $lib (version $VERSION)"
        else
            log_warn "✗ $lib not found"
            success=false
        fi
    done
    
    # Check ffmpeg binary
    if command -v ffmpeg &> /dev/null; then
        FFMPEG_VER=$(ffmpeg -version | head -n1 | cut -d' ' -f3)
        log_success "✓ ffmpeg binary ($FFMPEG_VER)"
    else
        log_warn "✗ ffmpeg binary not found (optional)"
    fi
    
    # Check headers
    if [ -f "/usr/include/libavformat/avformat.h" ] || \
       [ -f "/usr/local/include/libavformat/avformat.h" ]; then
        log_success "✓ FFmpeg headers found"
    else
        log_warn "✗ FFmpeg headers not found in standard locations"
        success=false
    fi
    
    echo ""
    if [ "$success" = true ]; then
        log_success "FFmpeg installation completed successfully!"
        echo ""
        echo "You can now build the project with:"
        echo "  ./build.sh build:cpp"
        echo ""
    else
        log_warn "Some components are missing. You may need to install them manually."
        echo ""
        echo "For advanced usage, you can also build FFmpeg from source:"
        echo "  See docs/BUILD.md for instructions"
        echo ""
    fi
}

show_help() {
    cat << EOF

FFmpeg Installation Script for Archoera Music Player

Usage: ./scripts/install-ffmpeg-linux.sh [command]

Commands:
    (default)   Auto-detect distro and install FFmpeg
    ubuntu      Install on Ubuntu/Debian/Mint
    fedora      Install on Fedora/RHEL/CentOS
    arch        Install on Arch Linux/Manjaro
    alpine      Install on Alpine Linux
    verify      Verify current FFmpeg installation
    help        Show this help message

Examples:
    ./scripts/install-ffmpeg-linux.sh          # Auto-detect and install
    ./scripts/install-ffmpeg-linux.sh ubuntu   # Force Ubuntu/Debian method
    ./scripts/install-ffmpeg-linux.sh verify   # Check if FFmpeg is installed

EOF
}

main() {
    echo "============================================================="
    echo "  FFmpeg Installation Script"
    echo "  For Archoera Music Player"
    echo "============================================================="
    echo ""
    
    detect_distro
    
    case "${1:-auto}" in
        ubuntu|debian|mint)
            install_ffmpeg_ubuntu
            ;;
        
        fedora|rhel|centos)
            install_ffmpeg_fedora
            ;;
        
        arch|manjaro)
            install_ffmpeg_arch
            ;;
        
        alpine)
            install_ffmpeg_alpine
            ;;
        
        verify|check)
            verify_installation
            ;;
        
        help|--help|-h)
            show_help
            ;;
        
        auto)
            case "$DISTRO" in
                ubuntu|debian|linuxmint|pop|elementary|zorin|mint)
                    install_ffmpeg_ubuntu
                    ;;
                
                fedora|rhel|centos|rocky|alma)
                    install_ffmpeg_fedora
                    ;;
                
                arch|manjaro|endeavour)
                    install_ffmpeg_arch
                    ;;
                
                alpine)
                    install_ffmpeg_alpine
                    ;;
                
                *)
                    log_error "Unsupported distribution: $DISTRO"
                    log_info "Please install FFmpeg manually:"
                    echo "  https://ffmpeg.org/download.html"
                    exit 1
                    ;;
            esac
            ;;
        
        *)
            log_error "Unknown command: $1"
            show_help
            exit 1
            ;;
    esac
}

# Run main function
main "$@"
