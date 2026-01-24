#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APK_DIR="${SCRIPT_DIR}/../apks"

echo "================================================"
echo "GrapheneOS Setup Script"
echo "================================================"
echo ""

show_help() {
    echo "Usage: $0 <command> [options]"
    echo ""
    echo "Commands:"
    echo "  pair <ip:port> <code>    Pair with device via wireless debugging"
    echo "  connect <ip:port>        Connect to paired device"
    echo "  settings                 Apply system settings via ADB"
    echo "  download                 Download essential APKs"
    echo "  install                  Install downloaded APKs"
    echo "  all <ip:port>            Run settings + download + install"
    echo "  status                   Check ADB connection status"
    echo ""
    echo "Examples:"
    echo "  $0 pair 192.168.1.100:37123 123456"
    echo "  $0 connect 192.168.1.100:5555"
    echo "  $0 settings"
    echo "  $0 all 192.168.1.100:5555"
}

check_adb() {
    if ! command -v adb &> /dev/null; then
        echo "ERROR: adb not found. Install with: brew install android-platform-tools"
        exit 1
    fi
}

check_connected() {
    if ! adb devices | grep -q "device$"; then
        echo "ERROR: No device connected. Run: $0 connect <ip:port>"
        exit 1
    fi
    echo "Device connected."
}

cmd_pair() {
    local addr="$1"
    local code="$2"
    
    if [[ -z "$addr" || -z "$code" ]]; then
        echo "Usage: $0 pair <ip:port> <pairing-code>"
        echo "Get these from: Settings → Developer options → Wireless debugging → Pair device"
        exit 1
    fi
    
    echo "Pairing with $addr using code $code..."
    adb pair "$addr" "$code"
    echo "Paired successfully."
}

cmd_connect() {
    local addr="$1"
    
    if [[ -z "$addr" ]]; then
        echo "Usage: $0 connect <ip:port>"
        echo "Get IP:port from: Settings → Developer options → Wireless debugging"
        exit 1
    fi
    
    echo "Connecting to $addr..."
    adb connect "$addr"
    adb devices
}

cmd_status() {
    echo "ADB devices:"
    adb devices -l
}

cmd_settings() {
    check_connected
    
    echo ""
    echo "Applying system settings..."
    echo ""
    
    echo "[1/7] Disabling auto time sync (prevents NTP pings)..."
    adb shell settings put global auto_time 0
    
    echo "[2/7] Enabling battery percentage in status bar..."
    adb shell settings put system status_bar_show_battery_percent 1
    
    echo "[3/7] Setting Private DNS to AdGuard..."
    adb shell settings put global private_dns_mode hostname
    adb shell settings put global private_dns_specifier dns.adguard-dns.com
    
    echo "[4/7] Setting screen timeout to 2 minutes..."
    adb shell settings put system screen_off_timeout 120000
    
    echo "[5/7] Disabling auto-rotate..."
    adb shell settings put system accelerometer_rotation 0
    
    echo "[6/7] Enabling stay awake while charging (for setup)..."
    adb shell settings put global stay_on_while_plugged_in 3
    
    echo "[7/7] Setting animation scales to 0.5x (snappier UI)..."
    adb shell settings put global window_animation_scale 0.5
    adb shell settings put global transition_animation_scale 0.5
    adb shell settings put global animator_duration_scale 0.5
    
    echo ""
    echo "Settings applied. Manual settings still required:"
    echo "  - Settings → Network & Internet → SIMs → LTE"
    echo "  - Settings → Security → Auto reboot → Disabled"
    echo "  - Settings → Security → Exploit protection timeouts"
    echo "  - Settings → Privacy → Screenshot EXIF timestamps"
}

cmd_download() {
    mkdir -p "$APK_DIR"
    cd "$APK_DIR"
    
    echo ""
    echo "Downloading APKs to $APK_DIR..."
    echo ""
    
    echo "[1/4] Downloading F-Droid..."
    curl -L -o "fdroid.apk" "https://f-droid.org/F-Droid.apk" 2>/dev/null || \
        wget -q -O "fdroid.apk" "https://f-droid.org/F-Droid.apk"
    
    echo "[2/4] Downloading Shizuku (latest release)..."
    SHIZUKU_URL=$(curl -s https://api.github.com/repos/RikkaApps/Shizuku/releases/latest | \
        grep "browser_download_url.*\.apk" | head -1 | cut -d '"' -f 4)
    if [[ -n "$SHIZUKU_URL" ]]; then
        curl -L -o "shizuku.apk" "$SHIZUKU_URL" 2>/dev/null || \
            wget -q -O "shizuku.apk" "$SHIZUKU_URL"
    else
        echo "  WARNING: Could not fetch Shizuku URL. Download manually."
    fi
    
    echo "[3/4] Downloading Aurora Store..."
    curl -L -o "aurora-store.apk" "https://aurorastore.org/AuroraStore.apk" 2>/dev/null || \
        wget -q -O "aurora-store.apk" "https://aurorastore.org/AuroraStore.apk" || \
        echo "  WARNING: Aurora Store download failed. Get from F-Droid after install."
    
    echo "[4/4] Downloading Obtainium (latest release)..."
    OBTAINIUM_URL=$(curl -s https://api.github.com/repos/ImranR98/Obtainium/releases/latest | \
        grep "browser_download_url.*\.apk" | grep -v "fdroid" | head -1 | cut -d '"' -f 4)
    if [[ -n "$OBTAINIUM_URL" ]]; then
        curl -L -o "obtainium.apk" "$OBTAINIUM_URL" 2>/dev/null || \
            wget -q -O "obtainium.apk" "$OBTAINIUM_URL"
    else
        echo "  WARNING: Could not fetch Obtainium URL. Download manually."
    fi
    
    echo ""
    echo "Downloaded APKs:"
    ls -lh "$APK_DIR"/*.apk 2>/dev/null || echo "No APKs found."
}

cmd_install() {
    check_connected
    
    if [[ ! -d "$APK_DIR" ]]; then
        echo "No APKs found. Run: $0 download"
        exit 1
    fi
    
    echo ""
    echo "Installing APKs..."
    echo ""
    
    for apk in "$APK_DIR"/*.apk; do
        if [[ -f "$apk" ]]; then
            echo "Installing $(basename "$apk")..."
            adb install -r "$apk" || echo "  WARNING: Failed to install $(basename "$apk")"
        fi
    done
    
    echo ""
    echo "Installation complete."
    echo ""
    echo "Next steps (on device):"
    echo "  1. Open Shizuku → Start via Wireless debugging → Pair"
    echo "  2. Open Aurora Store → Settings → Installation → Shizuku"
    echo "  3. Install remaining apps via Aurora Store"
}

cmd_all() {
    local addr="$1"
    
    if [[ -z "$addr" ]]; then
        echo "Usage: $0 all <ip:port>"
        exit 1
    fi
    
    cmd_connect "$addr"
    cmd_settings
    cmd_download
    cmd_install
    
    echo ""
    echo "================================================"
    echo "Setup complete!"
    echo "================================================"
    echo ""
    echo "Remaining manual steps:"
    echo "  1. On device: Settings → Security → Auto reboot → Disabled"
    echo "  2. On device: Settings → Security → Exploit protection → Set timeouts"
    echo "  3. On device: Open Shizuku → Pair via wireless debugging"
    echo "  4. On device: Aurora Store → Settings → Installation → Shizuku"
    echo ""
}

check_adb

case "${1:-}" in
    pair)
        cmd_pair "$2" "$3"
        ;;
    connect)
        cmd_connect "$2"
        ;;
    settings)
        cmd_settings
        ;;
    download)
        cmd_download
        ;;
    install)
        cmd_install
        ;;
    all)
        cmd_all "$2"
        ;;
    status)
        cmd_status
        ;;
    *)
        show_help
        ;;
esac
