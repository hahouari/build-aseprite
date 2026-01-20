#!/bin/bash
# ==============================================================================
#  ASEPRITE OPEN-SOURCE AUTO-BUILDER (Fedora & Ubuntu)
# ==============================================================================
#  PROVIDED BY: https://github.com/hahouari/
#
#  NOTICE: This script automates a LOCAL INSTALLATION of Aseprite for 
#  PERSONAL EVALUATION purposes as permitted by the Aseprite EULA.
# ==============================================================================

set -e

# --- UNINSTALL LOGIC ---
if [[ "$1" == "--uninstall" ]]; then
    INSTALLED_DIRS=$(ls -d $HOME/.local/aseprite-v* 2>/dev/null || true)
    
    if [ -z "$INSTALLED_DIRS" ]; then
        echo "No local Aseprite installations found."
        exit 0
    fi

    echo "The following will be DELETED:"
    echo "$INSTALLED_DIRS"
    echo "~/.local/bin/aseprite"
    echo "Desktop shortcuts, icons, and mime-type associations."
    echo ""
    read -p "Are you sure you want to uninstall ALL versions? [y/N]: " confirm
    [[ ! $confirm =~ ^[Yy]$ ]] && exit 1

    echo "Cleaning up..."
    rm -rf $HOME/.local/aseprite-v*
    rm -f $HOME/.local/bin/aseprite
    rm -f $HOME/.local/bin/aseprite-thumbnailer
    rm -f $HOME/.local/share/applications/aseprite.desktop
    rm -f $HOME/.local/share/icons/hicolor/*/apps/aseprite.png
    rm -f $HOME/.local/share/mime/packages/aseprite.xml
    rm -f $HOME/.local/share/thumbnailers/aseprite.thumbnailer

    update-mime-database "$HOME/.local/share/mime"
    update-desktop-database "$HOME/.local/share/applications"
    echo "Uninstall complete."
    exit 0
fi

# --- USER NOTICE ---
clear
echo "=================================================================="
echo "          ASEPRITE LINUX BUILDER (FEDORA / UBUNTU)                "
echo "=================================================================="
echo " Provided by: https://github.com/hahouari/"
echo ""
echo " IMPORTANT: Building requires Internet and 5-6GB of FREE RAM."
echo ""
echo " 1. SOURCE: Official Aseprite GitHub Repository."
echo " 2. LICENSE: For PERSONAL EVALUATION only (See EULA)."
echo " 3. SUPPORT: Please buy the official version at aseprite.org!"
echo "=================================================================="
echo ""
read -p " Do you agree to the Aseprite EULA and wish to proceed? [y/N]: " confirm

if [[ ! $confirm =~ ^[Yy]$ ]]; then
    echo " Installation cancelled."
    exit 1
fi

# --- STEP 1: OS DETECTION & DEPENDENCIES ---
echo "--> Detecting OS and installing build tools..."
if [ -f /etc/fedora-release ]; then
    PKG_MGR="dnf"
    DEPS="cmake ninja-build gcc-c++ libX11-devel libXcursor-devel libXi-devel libXrandr-devel mesa-libGL-devel fontconfig-devel pixman-devel freetype-devel harfbuzz-devel zlib-devel libpng-devel curl unzip git"
elif [ -f /etc/lsb-release ] || [ -f /etc/debian_version ]; then
    PKG_MGR="apt"
    DEPS="cmake ninja-build build-essential libx11-dev libxcursor-dev libxi-dev libxrandr-dev libgl1-mesa-dev libfontconfig1-dev libpixman-1-dev libfreetype6-dev libharfbuzz-dev zlib1g-dev libpng-dev curl unzip git"
else
    echo "Error: Unsupported distribution." && exit 1
fi

sudo $PKG_MGR install -y $DEPS

# --- STEP 2: VERSION VALIDATION ---
echo "--> Querying GitHub for available tags..."
ALL_TAGS=$(git ls-remote --tags --sort='v:refname' https://github.com/aseprite/aseprite.git | grep -o 'refs/tags/v[0-9.]*$' | sed 's|refs/tags/||')

if [ -n "$ASEPRITE_VERSION" ]; then
    if ! echo "$ALL_TAGS" | grep -qx "$ASEPRITE_VERSION"; then
        echo "Error: Version $ASEPRITE_VERSION does not exist in official tags."
        exit 1
    fi
else
    ASEPRITE_VERSION=$(echo "$ALL_TAGS" | tail -n1)
fi
echo "--> Targeting Version: $ASEPRITE_VERSION"

# --- STEP 3: BUILD ---
TEMP_DIR=$(mktemp -d /tmp/ase_build.XXXXXX)
git clone --branch "$ASEPRITE_VERSION" --depth 1 https://github.com/aseprite/aseprite.git "$TEMP_DIR"
cd "$TEMP_DIR"

# Force correct versioning in binary
echo "$ASEPRITE_VERSION" | sed 's/^v//' > VERSION
export ASEPRITE_VERSION=$ASEPRITE_VERSION

echo "--> Pre-fetching submodules (shallow)..."
git submodule update --init --recursive --depth 1

echo "--> Compiling Aseprite (this may take 10+ minutes)..."
chmod +x build.sh
./build.sh --auto --norun

# --- STEP 4: VERSIONED INSTALLATION ---
echo "--> Performing local installation..."
INSTALL_ROOT="$HOME/.local/aseprite-$ASEPRITE_VERSION"
mkdir -p "$INSTALL_ROOT"
mkdir -p "$HOME/.local/bin"

# Copy binary and critical data folder
cp -r build/bin/* "$INSTALL_ROOT/"

# Symlink for terminal access
ln -sf "$INSTALL_ROOT/aseprite" "$HOME/.local/bin/aseprite"

# --- STEP 5: DESKTOP INTEGRATION ---
echo "--> Setting up desktop integration..."

# Icons (hicolor theme)
for size in 16 32 48 64 128 256; do
    DEST_ICON_DIR="$HOME/.local/share/icons/hicolor/${size}x${size}/apps"
    mkdir -p "$DEST_ICON_DIR"
    cp "data/icons/ase${size}.png" "$DEST_ICON_DIR/aseprite.png"
done

# Desktop Entry
mkdir -p "$HOME/.local/share/applications"
cp "src/desktop/linux/aseprite.desktop" "$HOME/.local/share/applications/"
sed -i "s|Exec=aseprite|Exec=$INSTALL_ROOT/aseprite|g" "$HOME/.local/share/applications/aseprite.desktop"

# Mime Types & Thumbnailer
mkdir -p "$HOME/.local/share/mime/packages"
cp "src/desktop/linux/mime/aseprite.xml" "$HOME/.local/share/mime/packages/"

mkdir -p "$HOME/.local/share/thumbnailers"
cp "src/desktop/linux/gnome/aseprite.thumbnailer" "$HOME/.local/share/thumbnailers/"
cp "src/desktop/linux/aseprite-thumbnailer" "$HOME/.local/bin/"
chmod +x "$HOME/.local/bin/aseprite-thumbnailer"

# Update System Databases
update-mime-database "$HOME/.local/share/mime"
update-desktop-database "$HOME/.local/share/applications"
[ -x "$(command -v gtk-update-icon-cache)" ] && gtk-update-icon-cache "$HOME/.local/share/icons/hicolor"

# --- STEP 6: CLEANUP ---
echo "--> Cleaning up build artifacts..."
rm -rf "$TEMP_DIR"

echo "=================================================================="
echo " SUCCESS: Aseprite $ASEPRITE_VERSION local installation complete."
echo " Location: $INSTALL_ROOT"
echo "=================================================================="