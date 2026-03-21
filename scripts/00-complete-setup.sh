#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="$SCRIPT_DIR/../config"
CONFIG_FILE="$CONFIG_DIR/settings.conf"
DEVICE_ADDR=""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# Load configuration with defaults
load_config() {
    # Network defaults
    ENABLE_DISABLE_AUTO_TIME="true"
    
    # Timezone/Region settings
    ENABLE_TIMEZONE="true"
    TIMEZONE="Europe/Zurich"
    ENABLE_PRIVATE_DNS="true"
    PRIVATE_DNS_PROVIDER="dns.adguard-dns.com"
    ENABLE_PREFERRED_NETWORK="true"
    PREFERRED_NETWORK_MODE="9,9"
    
    # Display defaults
    ENABLE_SCREEN_TIMEOUT="true"
    SCREEN_TIMEOUT_MS="120000"
    ENABLE_BRIGHTNESS="false"
    BRIGHTNESS_VALUE="128"
    BRIGHTNESS_AUTO="true"
    ENABLE_DISABLE_AUTO_ROTATE="true"
    ENABLE_ANIMATION_SCALE="true"
    ANIMATION_SCALE="0.5"
    ENABLE_FONT_SCALE="false"
    FONT_SCALE="1.0"
    ENABLE_DARK_MODE="false"
    
    # Status bar & UI defaults
    ENABLE_BATTERY_PERCENTAGE="true"
    ENABLE_STAY_AWAKE_CHARGING="true"
    
    # Buttons & gestures defaults
    ENABLE_POWER_BUTTON_POWER="true"
    POWER_BUTTON_LONG_PRESS="0"
    
    # Sound & haptics defaults
    ENABLE_VOLUME_SETTINGS="false"
    VOLUME_MEDIA="5"
    VOLUME_NOTIFICATION="5"
    VOLUME_RING="5"
    VOLUME_ALARM="6"
    VOLUME_SYSTEM="5"
    ENABLE_HAPTIC_SETTINGS="false"
    HAPTIC_FEEDBACK="true"
    KEYBOARD_VIBRATION="true"
    VIBRATE_WHEN_RINGING="true"
    ENABLE_SOUND_SETTINGS="false"
    SOUND_EFFECTS="true"
    LOCK_SOUNDS="false"
    CHARGING_SOUNDS="true"
    
    # DND defaults
    ENABLE_DND="false"
    DND_MODE="0"
    
    # Location defaults
    ENABLE_LOCATION_SETTING="false"
    LOCATION_MODE="3"
    
    # Security defaults
    ENABLE_LOCK_TIMEOUT="false"
    LOCK_TIMEOUT_MS="5000"
    ENABLE_DISABLE_LOCK_SOUNDS="false"
    
    # Developer options defaults
    ENABLE_USB_DEBUGGING="false"
    ENABLE_WIRELESS_DEBUGGING="false"
    ENABLE_SHOW_TOUCHES="false"
    ENABLE_SHOW_LAYOUT_BOUNDS="false"
    
    # APK defaults
    INSTALL_FDROID="true"
    INSTALL_SHIZUKU="true"
    INSTALL_AURORA_STORE="true"
    INSTALL_OBTAINIUM="true"
    INSTALL_CHROME="true"
    INSTALL_APKMIRROR="true"
    CUSTOM_APK_URLS=""
    
    # Wallpaper defaults
    ENABLE_WALLPAPER="false"
    WALLPAPER_SOURCE="url"
    WALLPAPER_URL="https://images.unsplash.com/photo-1507525428034-b723cf961d3e?w=1920&q=80"
    WALLPAPER_LOCAL_PATH=""
    WALLPAPER_SET_LOCK_SCREEN="true"
    
    # Batch APK defaults (disabled - use recommended-apps.txt checklist instead)
    ENABLE_BATCH_APK_INSTALL="false"
    RECOMMENDED_APPS_FILE="config/recommended-apps.txt"
    
    # Backup defaults
    ENABLE_ADB_BACKUP="false"
    BACKUP_PATH="./backups"
    
    # Reminder defaults
    SHOW_MANUAL_SETTINGS_REMINDER="true"
    SHOW_SHIZUKU_SETUP_REMINDER="true"
    SHOW_AURORA_SETUP_REMINDER="true"
    
    # Load from config file if exists
    if [[ -f "$CONFIG_FILE" ]]; then
        source "$CONFIG_FILE"
        echo -e "${GREEN}✓ Loaded config from $CONFIG_FILE${NC}"
    else
        echo -e "${YELLOW}⚠ No config file found, using defaults${NC}"
        echo -e "  Create one at: $CONFIG_FILE"
    fi
}

# Load config at startup
load_config

# ADB wrapper that targets specific device
adb_cmd() {
    if [[ -n "$DEVICE_ADDR" ]]; then
        adb -s "$DEVICE_ADDR" "$@"
    else
        adb "$@"
    fi
}

detect_device() {
    local devices
    devices=$(adb devices | grep -v "List" | grep "device$" | awk '{print $1}')
    local count=$(echo "$devices" | grep -c .)
    
    if [[ $count -eq 0 ]]; then
        echo -e "${RED}No devices connected.${NC}"
        echo "Connect via: adb connect <ip:port>"
        exit 1
    elif [[ $count -eq 1 ]]; then
        DEVICE_ADDR=$(echo "$devices" | head -1)
        echo -e "Using device: ${GREEN}$DEVICE_ADDR${NC}"
    else
        echo -e "${YELLOW}Multiple devices detected:${NC}"
        echo "$devices" | nl
        echo ""
        
        local saved_addr=$(cat "$SCRIPT_DIR/.device_addr" 2>/dev/null || echo "")
        if [[ -n "$saved_addr" ]] && echo "$devices" | grep -q "^$saved_addr$"; then
            DEVICE_ADDR="$saved_addr"
            echo -e "Using saved device: ${GREEN}$DEVICE_ADDR${NC}"
        else
            local ip_device=$(echo "$devices" | grep -E "^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:" | head -1)
            if [[ -n "$ip_device" ]]; then
                DEVICE_ADDR="$ip_device"
                echo -e "Using IP device: ${GREEN}$DEVICE_ADDR${NC}"
            else
                DEVICE_ADDR=$(echo "$devices" | head -1)
                echo -e "Using first device: ${GREEN}$DEVICE_ADDR${NC}"
            fi
        fi
    fi
}

print_header() {
    echo ""
    echo -e "${BLUE}════════════════════════════════════════════════════════════════${NC}"
    echo -e "${BOLD}$1${NC}"
    echo -e "${BLUE}════════════════════════════════════════════════════════════════${NC}"
    echo ""
}

print_step() {
    echo -e "${GREEN}▶ $1${NC}"
}

print_manual() {
    echo -e "${YELLOW}✋ MANUAL: $1${NC}"
}

print_auto() {
    echo -e "${CYAN}🤖 AUTO: $1${NC}"
}

print_info() {
    echo -e "  $1"
}

wait_for_user() {
    echo ""
    echo -e "${BOLD}Press ENTER when ready to continue...${NC}"
    read -r
}

show_overview() {
    print_header "GrapheneOS Complete Setup Guide"
    
    echo -e "${RED}┌──────────────────────────────────────────────────────────────┐${NC}"
    echo -e "${RED}│  IMPORTANT: This script does NOT install GrapheneOS.         │${NC}"
    echo -e "${RED}│                                                              │${NC}"
    echo -e "${RED}│  GrapheneOS must ALREADY be installed on your device.        │${NC}"
    echo -e "${RED}│  To install GrapheneOS: https://grapheneos.org/install/web   │${NC}"
    echo -e "${RED}│                                                              │${NC}"
    echo -e "${RED}│  This script configures your device AFTER installation.      │${NC}"
    echo -e "${RED}└──────────────────────────────────────────────────────────────┘${NC}"
    echo ""
    echo -e "${BOLD}This script will guide you through post-install configuration.${NC}"
    echo ""
    echo "WHAT THIS SCRIPT DOES:"
    echo ""
    echo -e "${CYAN}🤖 AUTOMATED (via ADB):${NC}"
    echo "   • System settings (DNS, battery %, screen timeout, animations)"
    echo "   • Download APKs (F-Droid, Aurora Store, Obtainium)"
    echo "   • Install APKs to device"
    echo ""
    echo -e "${YELLOW}✋ MANUAL (on device):${NC}"
    echo "   • Enable wireless debugging & pairing"
    echo "   • GrapheneOS-specific settings (exploit protection, auto-reboot)"
    echo ""
    echo -e "${RED}⚠ IMPORTANT: ADB PAIRING REQUIRED${NC}"
    echo ""
    echo "   ${BOLD}ADB Pairing (computer → device)${NC}"
    echo "      Allows your computer to control the device via ADB"
    echo "      Done once per computer, persists across reboots"
    echo ""
    echo -e "${BOLD}PREREQUISITES:${NC}"
    echo "   ✓ GrapheneOS already installed and initial setup complete"
    echo "   ✓ Device and computer on same WiFi network"
    echo "   ✓ ADB installed (brew install android-platform-tools)"
    echo ""
    echo -e "${GREEN}NO USB CABLE NEEDED for this script - everything is wireless!${NC}"
    echo "   (USB was only needed for GrapheneOS installation)"
    echo ""
}

show_settings_summary() {
    print_header "Settings That Will Be Applied"
    
    echo -e "${CYAN}🤖 AUTOMATED SETTINGS (via ADB):${NC}"
    echo ""
    echo "   Setting                          Status     Value"
    echo "   ───────────────────────────────  ─────────  ─────────────────────"
    
    # Network
    local status; local val
    [[ "$ENABLE_DISABLE_AUTO_TIME" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    printf "   %-34s %-17b %s\n" "Auto time sync disable" "$status" "(prevents NTP pings)"
    
    [[ "$ENABLE_PRIVATE_DNS" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    printf "   %-34s %-17b %s\n" "Private DNS" "$status" "$PRIVATE_DNS_PROVIDER"
    
    [[ "$ENABLE_PREFERRED_NETWORK" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    printf "   %-34s %-17b %s\n" "Preferred network type" "$status" "LTE"
    
    # Display
    [[ "$ENABLE_SCREEN_TIMEOUT" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    printf "   %-34s %-17b %s\n" "Screen timeout" "$status" "$((SCREEN_TIMEOUT_MS / 60000)) min"
    
    [[ "$ENABLE_BRIGHTNESS" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    [[ "$BRIGHTNESS_AUTO" == "true" ]] && val="auto" || val="$BRIGHTNESS_VALUE/255"
    printf "   %-34s %-17b %s\n" "Brightness" "$status" "$val"
    
    [[ "$ENABLE_DISABLE_AUTO_ROTATE" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    printf "   %-34s %-17b %s\n" "Auto-rotate disable" "$status" ""
    
    [[ "$ENABLE_ANIMATION_SCALE" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    printf "   %-34s %-17b %s\n" "Animation scale" "$status" "${ANIMATION_SCALE}x"
    
    [[ "$ENABLE_FONT_SCALE" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    printf "   %-34s %-17b %s\n" "Font scale" "$status" "${FONT_SCALE}x"
    
    [[ "$ENABLE_DARK_MODE" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    printf "   %-34s %-17b %s\n" "Dark mode" "$status" ""
    
    # Status bar
    [[ "$ENABLE_BATTERY_PERCENTAGE" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    printf "   %-34s %-17b %s\n" "Battery percentage" "$status" "(in status bar)"
    
    [[ "$ENABLE_STAY_AWAKE_CHARGING" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    printf "   %-34s %-17b %s\n" "Stay awake while charging" "$status" ""
    
    # Buttons
    [[ "$ENABLE_POWER_BUTTON_POWER" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    printf "   %-34s %-17b %s\n" "Power button = power menu" "$status" "(not assistant)"
    
    # Sound
    [[ "$ENABLE_VOLUME_SETTINGS" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    printf "   %-34s %-17b %s\n" "Volume levels" "$status" "media=$VOLUME_MEDIA"
    
    [[ "$ENABLE_HAPTIC_SETTINGS" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    printf "   %-34s %-17b %s\n" "Haptic feedback" "$status" ""
    
    [[ "$ENABLE_SOUND_SETTINGS" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    printf "   %-34s %-17b %s\n" "System sounds" "$status" ""
    
    # Other
    [[ "$ENABLE_DND" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    printf "   %-34s %-17b %s\n" "Do Not Disturb" "$status" ""
    
    [[ "$ENABLE_LOCATION_SETTING" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    printf "   %-34s %-17b %s\n" "Location mode" "$status" ""
    
    [[ "$ENABLE_LOCK_TIMEOUT" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    printf "   %-34s %-17b %s\n" "Lock timeout" "$status" "$((LOCK_TIMEOUT_MS / 1000))s"
    
    [[ "$ENABLE_SHOW_TOUCHES" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    printf "   %-34s %-17b %s\n" "Show touches" "$status" "(for recording)"
    
    # Wallpaper
    [[ "$ENABLE_WALLPAPER" == "true" ]] && status="${GREEN}ON${NC}" || status="${YELLOW}skip${NC}"
    local wp_source="$WALLPAPER_SOURCE"
    [[ "$WALLPAPER_SOURCE" == "url" ]] && wp_source="beach (Unsplash)"
    printf "   %-34s %-17b %s\n" "Custom wallpaper" "$status" "$wp_source"
    
    echo ""
    echo -e "${YELLOW}✋ MANUAL SETTINGS (GrapheneOS-specific, not in standard ADB):${NC}"
    echo ""
    echo "   Setting                          Path"
    echo "   ───────────────────────────────  ─────────────────────────────────────"
    echo "   Auto-reboot → Disabled           Settings → Security → More → Auto reboot"
    echo "   Screenshot EXIF → ON             Settings → Privacy → Screenshot timestamp"
    echo "   WiFi auto-off → 30 min           Settings → Security → Exploit protection"
    echo "   Bluetooth auto-off → 30 min      Settings → Security → Exploit protection"
    echo "   NFC auto-off → 30 min            Settings → Security → Exploit protection"
    echo ""
}

show_apps_summary() {
    print_header "Apps That Will Be Installed"
    
    echo -e "${CYAN}🤖 AUTOMATED DOWNLOAD & INSTALL (via ADB):${NC}"
    echo ""
    echo "   App              Source                  Purpose"
    echo "   ───────────────  ──────────────────────  ─────────────────────────────"
    echo "   F-Droid          f-droid.org             Open source app store"
    echo "   Aurora Store     aurorastore.org         Google Play alternative"
    echo "   Obtainium        GitHub                  Direct APK updates from GitHub"
    echo ""
    echo -e "${YELLOW}✋ MANUAL INSTALL (via Aurora Store after setup):${NC}"
    echo ""
    echo "   Communication: Signal, Session, Telegram X, WhatsApp, Discord"
    echo "   Email:         EdisonMail"
    echo "   Media:         VLC, NewPipe, Plexamp, AntennaPod, Neutron Player"
    echo "   Productivity:  Joplin, KeePassDX, FreeOTP, DavX5"
    echo "   Finance:       Aqua Wallet, CoinGecko, UBS Twint"
    echo "   Travel:        SBB Mobile, Uber, osmAND"
    echo "   Utilities:     Brave, ExpressVPN, Simple Contacts"
    echo ""
    echo "   Full list: See SETUP.md → Part 5: App Installation List"
    echo ""
}

phase_1_enable_wireless_debugging() {
    print_header "PHASE 1: Enable Wireless Debugging"
    
    print_manual "Complete these steps ON YOUR DEVICE:"
    echo ""
    echo "   1. Open Settings → About phone"
    echo "   2. Tap 'Build number' 7 times → Developer Options unlocked"
    echo "   3. Go to Settings → System → Developer options"
    echo "   4. Scroll to 'Wireless debugging' → Toggle ON"
    echo "   5. Tap 'Wireless debugging' to enter submenu"
    echo "   6. Note the IP address and port (e.g., 192.168.1.100:5555)"
    echo ""
    
    wait_for_user
    
    echo -e "Enter the ${BOLD}main IP:port${NC} from Wireless debugging screen"
    echo -n "(e.g., 192.168.1.100:5555): "
    read -r MAIN_ADDR
    
    echo "$MAIN_ADDR" > "$SCRIPT_DIR/.device_addr"
    echo ""
    echo -e "Saved device address: ${GREEN}$MAIN_ADDR${NC}"
}

phase_2_pair_device() {
    print_header "PHASE 2: ADB Pairing (Computer → Device)"
    
    echo -e "${CYAN}This is PAIRING 1 of 2: Connects your COMPUTER to the device${NC}"
    echo ""
    print_manual "ON YOUR DEVICE:"
    echo ""
    echo "   1. In Wireless debugging menu, tap 'Pair device with pairing code'"
    echo "   2. Note the pairing IP:port (DIFFERENT from main port)"
    echo "   3. Note the 6-digit pairing code"
    echo ""
    
    wait_for_user
    
    echo -n "Enter pairing IP:port (e.g., 192.168.1.100:37123): "
    read -r PAIR_ADDR
    
    echo -n "Enter 6-digit pairing code: "
    read -r PAIR_CODE
    
    echo ""
    print_auto "Pairing with device..."
    
    local pair_output
    pair_output=$(adb pair "$PAIR_ADDR" "$PAIR_CODE" 2>&1)
    echo "$pair_output"
    if echo "$pair_output" | grep -qi "successfully paired\|paired to\|success"; then
        echo -e "${GREEN}✓ Paired successfully${NC}"
    else
        echo -e "${RED}✗ Pairing failed. Check code and try again.${NC}"
        exit 1
    fi
}

phase_3_connect() {
    print_header "PHASE 3: Connect to Device"
    
    MAIN_ADDR=$(cat "$SCRIPT_DIR/.device_addr" 2>/dev/null || echo "")
    
    if [[ -z "$MAIN_ADDR" ]]; then
        echo -n "Enter main IP:port: "
        read -r MAIN_ADDR
    fi
    
    print_auto "Connecting to $MAIN_ADDR..."
    
    local connect_output
    connect_output=$(adb connect "$MAIN_ADDR" 2>&1)
    echo "$connect_output"
    if echo "$connect_output" | grep -qi "connected to\|already connected"; then
        echo ""
        DEVICE_ADDR="$MAIN_ADDR"
        echo -e "Using device: ${GREEN}$DEVICE_ADDR${NC}"
        echo ""
        echo -e "${GREEN}✓ Connected successfully${NC}"
    else
        echo -e "${RED}✗ Connection failed${NC}"
        exit 1
    fi
}

phase_4_apply_settings() {
    print_header "PHASE 4: Apply System Settings"
    
    print_auto "Applying settings via ADB (based on config)..."
    echo ""
    
    local step=0
    local total=0
    
    # Count enabled settings
    [[ "$ENABLE_DISABLE_AUTO_TIME" == "true" ]] && ((total++))
    [[ "$ENABLE_BATTERY_PERCENTAGE" == "true" ]] && ((total++))
    [[ "$ENABLE_PRIVATE_DNS" == "true" ]] && ((total++))
    [[ "$ENABLE_SCREEN_TIMEOUT" == "true" ]] && ((total++))
    [[ "$ENABLE_BRIGHTNESS" == "true" ]] && ((total++))
    [[ "$ENABLE_DISABLE_AUTO_ROTATE" == "true" ]] && ((total++))
    [[ "$ENABLE_STAY_AWAKE_CHARGING" == "true" ]] && ((total++))
    [[ "$ENABLE_ANIMATION_SCALE" == "true" ]] && ((total++))
    [[ "$ENABLE_FONT_SCALE" == "true" ]] && ((total++))
    [[ "$ENABLE_DARK_MODE" == "true" ]] && ((total++))
    [[ "$ENABLE_PREFERRED_NETWORK" == "true" ]] && ((total++))
    [[ "$ENABLE_POWER_BUTTON_POWER" == "true" ]] && ((total++))
    [[ "$ENABLE_VOLUME_SETTINGS" == "true" ]] && ((total++))
    [[ "$ENABLE_HAPTIC_SETTINGS" == "true" ]] && ((total++))
    [[ "$ENABLE_SOUND_SETTINGS" == "true" ]] && ((total++))
    [[ "$ENABLE_DND" == "true" ]] && ((total++))
    [[ "$ENABLE_LOCATION_SETTING" == "true" ]] && ((total++))
    [[ "$ENABLE_LOCK_TIMEOUT" == "true" ]] && ((total++))
    [[ "$ENABLE_DISABLE_LOCK_SOUNDS" == "true" ]] && ((total++))
    [[ "$ENABLE_SHOW_TOUCHES" == "true" ]] && ((total++))
    [[ "$ENABLE_SHOW_LAYOUT_BOUNDS" == "true" ]] && ((total++))
    [[ "$ENABLE_TIMEZONE" == "true" ]] && ((total++))
    
    # --- NETWORK SETTINGS ---
    
    if [[ "$ENABLE_DISABLE_AUTO_TIME" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Disabling auto time sync..."
        adb_cmd shell settings put global auto_time 0
        echo -e "      ${GREEN}✓${NC} Auto time sync disabled"
    fi
    
    # Always set 24-hour time format
    ((step++))
    echo "[$step/$total] Setting 24-hour time format..."
    adb_cmd shell settings put system time_12_24 24
    echo -e "      ${GREEN}✓${NC} 24-hour time format enabled"
    
    if [[ "$ENABLE_TIMEZONE" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Setting timezone to $TIMEZONE..."
        adb_cmd shell service call alarm 3 s16 "$TIMEZONE"
        echo -e "      ${GREEN}✓${NC} Timezone set to $TIMEZONE"
    fi
    
    if [[ "$ENABLE_PRIVATE_DNS" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Setting Private DNS to $PRIVATE_DNS_PROVIDER..."
        adb_cmd shell settings put global private_dns_mode hostname
        adb_cmd shell settings put global private_dns_specifier "$PRIVATE_DNS_PROVIDER"
        echo -e "      ${GREEN}✓${NC} Private DNS set to $PRIVATE_DNS_PROVIDER"
    else
        # Explicitly disable Private DNS to avoid DNS resolution failures
        adb_cmd shell settings put global private_dns_mode off 2>/dev/null || true
        echo "      Private DNS disabled (using network default DNS)"
    fi
    
    if [[ "$ENABLE_PREFERRED_NETWORK" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Setting preferred network mode (LTE)..."
        adb_cmd shell settings put global preferred_network_mode "$PREFERRED_NETWORK_MODE"
        echo -e "      ${GREEN}✓${NC} Preferred network mode set"
    fi
    
    # --- DISPLAY SETTINGS ---
    
    if [[ "$ENABLE_SCREEN_TIMEOUT" == "true" ]]; then
        ((step++))
        local timeout_min=$((SCREEN_TIMEOUT_MS / 60000))
        echo "[$step/$total] Setting screen timeout to $timeout_min minutes..."
        adb_cmd shell settings put system screen_off_timeout "$SCREEN_TIMEOUT_MS"
        echo -e "      ${GREEN}✓${NC} Screen timeout set to $timeout_min minutes"
    fi
    
    if [[ "$ENABLE_BRIGHTNESS" == "true" ]]; then
        ((step++))
        if [[ "$BRIGHTNESS_AUTO" == "true" ]]; then
            echo "[$step/$total] Enabling auto-brightness..."
            adb_cmd shell settings put system screen_brightness_mode 1
            echo -e "      ${GREEN}✓${NC} Auto-brightness enabled"
        else
            echo "[$step/$total] Setting brightness to $BRIGHTNESS_VALUE..."
            adb_cmd shell settings put system screen_brightness_mode 0
            adb_cmd shell settings put system screen_brightness "$BRIGHTNESS_VALUE"
            echo -e "      ${GREEN}✓${NC} Brightness set to $BRIGHTNESS_VALUE/255"
        fi
    fi
    
    if [[ "$ENABLE_DISABLE_AUTO_ROTATE" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Disabling auto-rotate..."
        adb_cmd shell settings put system accelerometer_rotation 0
        echo -e "      ${GREEN}✓${NC} Auto-rotate disabled"
    fi
    
    if [[ "$ENABLE_ANIMATION_SCALE" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Setting animation scales to ${ANIMATION_SCALE}x..."
        adb_cmd shell settings put global window_animation_scale "$ANIMATION_SCALE"
        adb_cmd shell settings put global transition_animation_scale "$ANIMATION_SCALE"
        adb_cmd shell settings put global animator_duration_scale "$ANIMATION_SCALE"
        echo -e "      ${GREEN}✓${NC} Animations set to ${ANIMATION_SCALE}x"
    fi
    
    if [[ "$ENABLE_FONT_SCALE" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Setting font scale to ${FONT_SCALE}..."
        adb_cmd shell settings put system font_scale "$FONT_SCALE"
        echo -e "      ${GREEN}✓${NC} Font scale set to ${FONT_SCALE}"
    fi
    
    if [[ "$ENABLE_DARK_MODE" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Enabling dark mode..."
        adb_cmd shell cmd uimode night yes
        echo -e "      ${GREEN}✓${NC} Dark mode enabled"
    fi
    
    # --- STATUS BAR & UI ---
    
    if [[ "$ENABLE_BATTERY_PERCENTAGE" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Enabling battery percentage..."
        adb_cmd shell settings put system status_bar_show_battery_percent 1
        echo -e "      ${GREEN}✓${NC} Battery percentage enabled"
    fi
    
    if [[ "$ENABLE_STAY_AWAKE_CHARGING" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Enabling stay awake while charging..."
        adb_cmd shell settings put global stay_on_while_plugged_in 3
        echo -e "      ${GREEN}✓${NC} Stay awake enabled"
    fi
    
    # --- BUTTONS & GESTURES ---
    
    if [[ "$ENABLE_POWER_BUTTON_POWER" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Setting power button to show power menu..."
        adb_cmd shell settings put secure power_button_long_press 0
        adb_cmd shell settings put global power_button_long_press 0
        adb_cmd shell settings put secure long_press_power_global_actions 1
        adb_cmd shell settings put secure assist_gesture_enabled 0
        adb_cmd shell settings put secure assist_long_press_home_enabled 0
        echo -e "      ${GREEN}✓${NC} Power button = power menu (not assistant)"
    fi
    
    # --- SOUND & HAPTICS ---
    
    if [[ "$ENABLE_VOLUME_SETTINGS" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Setting volume levels..."
        adb_cmd shell media volume --stream 3 --set "$VOLUME_MEDIA" --show
        adb_cmd shell media volume --stream 5 --set "$VOLUME_NOTIFICATION" --show
        adb_cmd shell media volume --stream 2 --set "$VOLUME_RING" --show
        adb_cmd shell media volume --stream 4 --set "$VOLUME_ALARM" --show
        adb_cmd shell media volume --stream 1 --set "$VOLUME_SYSTEM" --show
        echo -e "      ${GREEN}✓${NC} Volumes: media=$VOLUME_MEDIA, notif=$VOLUME_NOTIFICATION, ring=$VOLUME_RING"
    fi
    
    if [[ "$ENABLE_HAPTIC_SETTINGS" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Configuring haptic feedback..."
        if [[ "$HAPTIC_FEEDBACK" == "true" ]]; then
            adb_cmd shell settings put system haptic_feedback_enabled 1
        else
            adb_cmd shell settings put system haptic_feedback_enabled 0
        fi
        if [[ "$VIBRATE_WHEN_RINGING" == "true" ]]; then
            adb_cmd shell settings put system vibrate_when_ringing 1
        else
            adb_cmd shell settings put system vibrate_when_ringing 0
        fi
        echo -e "      ${GREEN}✓${NC} Haptic feedback configured"
    fi
    
    if [[ "$ENABLE_SOUND_SETTINGS" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Configuring system sounds..."
        if [[ "$SOUND_EFFECTS" == "true" ]]; then
            adb_cmd shell settings put system sound_effects_enabled 1
        else
            adb_cmd shell settings put system sound_effects_enabled 0
        fi
        if [[ "$LOCK_SOUNDS" == "true" ]]; then
            adb_cmd shell settings put system lockscreen_sounds_enabled 1
        else
            adb_cmd shell settings put system lockscreen_sounds_enabled 0
        fi
        if [[ "$CHARGING_SOUNDS" == "true" ]]; then
            adb_cmd shell settings put global charging_sounds_enabled 1
        else
            adb_cmd shell settings put global charging_sounds_enabled 0
        fi
        echo -e "      ${GREEN}✓${NC} System sounds configured"
    fi
    
    # --- DO NOT DISTURB ---
    
    if [[ "$ENABLE_DND" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Setting Do Not Disturb mode..."
        adb_cmd shell settings put global zen_mode "$DND_MODE"
        local dnd_desc="off"
        case "$DND_MODE" in
            1) dnd_desc="priority only" ;;
            2) dnd_desc="total silence" ;;
            3) dnd_desc="alarms only" ;;
        esac
        echo -e "      ${GREEN}✓${NC} DND set to $dnd_desc"
    fi
    
    # --- LOCATION ---
    
    if [[ "$ENABLE_LOCATION_SETTING" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Setting location mode..."
        adb_cmd shell settings put secure location_mode "$LOCATION_MODE"
        local loc_desc="high accuracy"
        case "$LOCATION_MODE" in
            0) loc_desc="off" ;;
            1) loc_desc="sensors only" ;;
            2) loc_desc="battery saving" ;;
        esac
        echo -e "      ${GREEN}✓${NC} Location mode set to $loc_desc"
    fi
    
    # --- SECURITY & PRIVACY ---
    
    if [[ "$ENABLE_LOCK_TIMEOUT" == "true" ]]; then
        ((step++))
        local lock_sec=$((LOCK_TIMEOUT_MS / 1000))
        echo "[$step/$total] Setting lock screen timeout to ${lock_sec}s..."
        adb_cmd shell settings put secure lock_screen_lock_after_timeout "$LOCK_TIMEOUT_MS"
        echo -e "      ${GREEN}✓${NC} Lock timeout set to ${lock_sec} seconds"
    fi
    
    if [[ "$ENABLE_DISABLE_LOCK_SOUNDS" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Disabling lock screen sounds..."
        adb_cmd shell settings put system lockscreen_sounds_enabled 0
        echo -e "      ${GREEN}✓${NC} Lock screen sounds disabled"
    fi
    
    # --- DEVELOPER OPTIONS ---
    
    if [[ "$ENABLE_SHOW_TOUCHES" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Enabling show touches..."
        adb_cmd shell settings put system show_touches 1
        echo -e "      ${GREEN}✓${NC} Show touches enabled (for screen recording)"
    fi
    
    if [[ "$ENABLE_SHOW_LAYOUT_BOUNDS" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Enabling layout bounds..."
        adb_cmd shell setprop debug.layout true
        adb_cmd shell service call activity 1599295570
        echo -e "      ${GREEN}✓${NC} Layout bounds enabled"
    fi
    
    echo ""
    if [[ $total -eq 0 ]]; then
        echo -e "${YELLOW}⚠ No settings enabled in config${NC}"
    else
        echo -e "${GREEN}✓ Applied $total settings${NC}"
    fi
    echo ""
    echo -e "${YELLOW}Note: Some GrapheneOS-specific settings cannot be automated:${NC}"
    echo "      - Auto-reboot timeout"
    echo "      - Exploit protection (WiFi/Bluetooth/NFC auto-off)"
    echo "      - Screenshot EXIF timestamp"
    echo "      These must be configured manually in Settings."
}

phase_5_download_apks() {
    print_header "PHASE 5: Download APKs"
    
    APK_DIR="$SCRIPT_DIR/../apks"
    mkdir -p "$APK_DIR"
    cd "$APK_DIR"
    
    print_auto "Downloading APKs to $APK_DIR (based on config)..."
    echo ""
    
    local step=0
    local total=0
    local custom_count=0
    [[ "$INSTALL_FDROID" == "true" ]] && ((total++))
    [[ "$INSTALL_SHIZUKU" == "true" ]] && ((total++))
    [[ "$INSTALL_AURORA_STORE" == "true" ]] && ((total++))
    [[ "$INSTALL_OBTAINIUM" == "true" ]] && ((total++))
    [[ "$INSTALL_CHROME" == "true" ]] && ((total++))
    [[ "$INSTALL_APKMIRROR" == "true" ]] && ((total++))
    
    if [[ -n "$CUSTOM_APK_URLS" ]]; then
        for url in $CUSTOM_APK_URLS; do
            ((custom_count++))
            ((total++))
        done
    fi
    
    if [[ $total -eq 0 ]]; then
        echo -e "${YELLOW}⚠ No APKs enabled in config${NC}"
        return
    fi
    
    if [[ "$INSTALL_FDROID" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Downloading F-Droid..."
        if curl -L -o "fdroid.apk" "https://f-droid.org/F-Droid.apk" 2>/dev/null && \
                file "fdroid.apk" 2>/dev/null | grep -q "Zip\|Android"; then
            echo -e "      ${GREEN}✓${NC} F-Droid downloaded"
        else
            rm -f "fdroid.apk"
            echo -e "      ${YELLOW}⚠${NC} F-Droid download failed"
        fi
    fi
    
    if [[ "$INSTALL_AURORA_STORE" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Downloading Aurora Store (from F-Droid)..."
        local aurora_version
        aurora_version=$(curl -s "https://f-droid.org/api/v1/packages/com.aurora.store" 2>/dev/null | \
            grep -o '"suggestedVersionCode":[0-9]*' | grep -o '[0-9]*')
        local aurora_downloaded=false
        if [[ -n "$aurora_version" ]]; then
            if curl -L -o "aurora-store.apk" \
                    "https://f-droid.org/repo/com.aurora.store_${aurora_version}.apk" 2>/dev/null && \
                    file "aurora-store.apk" 2>/dev/null | grep -q "Zip\|Android"; then
                aurora_downloaded=true
            fi
        fi
        if [[ "$aurora_downloaded" == "true" ]]; then
            echo -e "      ${GREEN}✓${NC} Aurora Store downloaded"
        else
            rm -f "aurora-store.apk"
            echo -e "      ${YELLOW}⚠${NC} Aurora Store download failed - install from F-Droid later"
        fi
    fi
    
    if [[ "$INSTALL_OBTAINIUM" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Downloading Obtainium..."
        OBTAINIUM_URL=$(curl -s https://api.github.com/repos/ImranR98/Obtainium/releases/latest | \
            grep "browser_download_url.*\.apk" | grep -v "fdroid" | head -1 | cut -d '"' -f 4)
        if [[ -n "$OBTAINIUM_URL" ]] && curl -L -o "obtainium.apk" "$OBTAINIUM_URL" 2>/dev/null && \
                file "obtainium.apk" 2>/dev/null | grep -q "Zip\|Android"; then
            echo -e "      ${GREEN}✓${NC} Obtainium downloaded"
        else
            rm -f "obtainium.apk"
            echo -e "      ${YELLOW}⚠${NC} Obtainium download failed - install from F-Droid later"
        fi
    fi
    
    if [[ "$INSTALL_CHROME" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Downloading Chrome..."
        # Chrome is only available via Google Play - install via Aurora Store after setup
        echo -e "      ${YELLOW}⚠${NC} Chrome cannot be auto-downloaded (Google Play only)"
        echo -e "         Install via Aurora Store after setup: search 'Google Chrome'"
    fi
    
    if [[ "$INSTALL_APKMIRROR" == "true" ]]; then
        ((step++))
        echo "[$step/$total] Downloading APKMirror Installer..."
        # Try GitHub releases for APKMirror Installer
        APKMIRROR_URL=$(curl -s https://api.github.com/repos/apkmirror/apkmirror-installer/releases/latest 2>/dev/null | \
            grep "browser_download_url.*\.apk" | head -1 | cut -d '"' -f 4)
        if [[ -n "$APKMIRROR_URL" ]] && curl -L -o "apkmirror-installer.apk" "$APKMIRROR_URL" 2>/dev/null && \
                file "apkmirror-installer.apk" 2>/dev/null | grep -q "Zip\|Android"; then
            echo -e "      ${GREEN}✓${NC} APKMirror Installer downloaded"
        else
            rm -f "apkmirror-installer.apk"
            echo -e "      ${YELLOW}⚠${NC} APKMirror Installer download failed"
            echo -e "         Download manually from: https://www.apkmirror.com/apk/apkmirror/apkmirror-installer/"
        fi
    fi
    
    if [[ -n "$CUSTOM_APK_URLS" ]]; then
        local idx=1
        for url in $CUSTOM_APK_URLS; do
            ((step++))
            local filename=$(basename "$url")
            [[ -z "$filename" || "$filename" == "$url" ]] && filename="custom-$idx.apk"
            echo "[$step/$total] Downloading custom APK: $filename..."
            if curl -L -o "$filename" "$url" 2>/dev/null; then
                echo -e "      ${GREEN}✓${NC} $filename downloaded"
            else
                echo -e "      ${YELLOW}⚠${NC} Failed to download $url"
            fi
            ((idx++))
        done
    fi
    
    echo ""
    echo "Downloaded files:"
    ls -lh "$APK_DIR"/*.apk 2>/dev/null || echo "No APKs downloaded"
}

phase_6_install_apks() {
    print_header "PHASE 6: Install APKs"
    
    APK_DIR="$SCRIPT_DIR/../apks"
    
    if [[ ! -d "$APK_DIR" ]] || [[ -z "$(ls -A "$APK_DIR"/*.apk 2>/dev/null)" ]]; then
        echo -e "${YELLOW}No APKs to install. Skipping.${NC}"
        return
    fi
    
    print_auto "Installing APKs via ADB..."
    echo ""
    
    for apk in "$APK_DIR"/*.apk; do
        if [[ -f "$apk" ]]; then
            name=$(basename "$apk")
            echo -n "Installing $name... "
            local install_output
            install_output=$(adb_cmd install -r "$apk" 2>&1) || true
            if echo "$install_output" | grep -q "Success"; then
                echo -e "${GREEN}✓${NC}"
            else
                echo -e "${YELLOW}⚠ Failed: $install_output${NC}"
            fi
        fi
    done
    
    echo ""
    echo -e "${GREEN}✓ APK installation complete${NC}"
    
    echo ""
    print_auto "Granting app permissions..."
    
    # F-Droid permissions - allow installing apps
    adb_cmd shell appops set org.fdroid.fdroid REQUEST_INSTALL_PACKAGES allow 2>/dev/null && \
        echo -e "   ${GREEN}✓${NC} F-Droid: Install unknown apps" || true
    adb_cmd shell pm grant org.fdroid.fdroid android.permission.POST_NOTIFICATIONS 2>/dev/null && \
        echo -e "   ${GREEN}✓${NC} F-Droid: Notifications" || true
    adb_cmd shell dumpsys deviceidle whitelist +org.fdroid.fdroid >/dev/null 2>&1 && \
        echo -e "   ${GREEN}✓${NC} F-Droid: Battery exemption" || true
    
    # Aurora Store permissions
    adb_cmd shell appops set com.aurora.store REQUEST_INSTALL_PACKAGES allow 2>/dev/null && \
        echo -e "   ${GREEN}✓${NC} Aurora Store: Install unknown apps" || true
    adb_cmd shell pm grant com.aurora.store android.permission.POST_NOTIFICATIONS 2>/dev/null && \
        echo -e "   ${GREEN}✓${NC} Aurora Store: Notifications" || true
    adb_cmd shell dumpsys deviceidle whitelist +com.aurora.store >/dev/null 2>&1 && \
        echo -e "   ${GREEN}✓${NC} Aurora Store: Background downloads (battery exemption)" || true
    
    # Obtainium permissions - allow installing apps
    adb_cmd shell appops set dev.imranr.obtainium REQUEST_INSTALL_PACKAGES allow 2>/dev/null && \
        echo -e "   ${GREEN}✓${NC} Obtainium: Install unknown apps" || true
    
    # Files app / file managers - allow sideloading APKs from Downloads
    adb_cmd shell appops set com.google.android.documentsui REQUEST_INSTALL_PACKAGES allow 2>/dev/null && \
        echo -e "   ${GREEN}✓${NC} Files: Install unknown apps (sideload from Downloads)" || true
    adb_cmd shell appops set com.android.documentsui REQUEST_INSTALL_PACKAGES allow 2>/dev/null && \
        echo -e "   ${GREEN}✓${NC} DocumentsUI: Install unknown apps" || true
    
    echo ""
}

phase_6b_set_wallpaper() {
    if [[ "$ENABLE_WALLPAPER" != "true" ]]; then
        echo -e "${YELLOW}Skipping wallpaper (disabled in config)${NC}"
        return
    fi
    
    print_header "PHASE 6B: Set Wallpaper"
    
    WALLPAPER_DIR="$SCRIPT_DIR/../wallpapers"
    mkdir -p "$WALLPAPER_DIR"
    
    local wallpaper_file=""
    
    if [[ "$WALLPAPER_SOURCE" == "url" ]]; then
        print_auto "Downloading wallpaper..."
        wallpaper_file="$WALLPAPER_DIR/wallpaper.jpg"
        
        if curl -L -s -o "$wallpaper_file" "$WALLPAPER_URL"; then
            echo -e "   ${GREEN}✓${NC} Wallpaper downloaded"
        else
            echo -e "   ${RED}✗${NC} Failed to download wallpaper"
            return
        fi
    elif [[ "$WALLPAPER_SOURCE" == "local" ]]; then
        if [[ -f "$WALLPAPER_LOCAL_PATH" ]]; then
            wallpaper_file="$WALLPAPER_LOCAL_PATH"
            echo -e "   ${GREEN}✓${NC} Using local wallpaper: $wallpaper_file"
        else
            echo -e "   ${RED}✗${NC} Local wallpaper not found: $WALLPAPER_LOCAL_PATH"
            return
        fi
    fi
    
    if [[ -z "$wallpaper_file" ]] || [[ ! -f "$wallpaper_file" ]]; then
        echo -e "   ${RED}✗${NC} No valid wallpaper file"
        return
    fi
    
    print_auto "Pushing wallpaper to device..."
    local device_path="/sdcard/Download/wallpaper.jpg"
    
    if adb_cmd push "$wallpaper_file" "$device_path" >/dev/null 2>&1; then
        echo -e "   ${GREEN}✓${NC} Wallpaper pushed to device"
    else
        echo -e "   ${RED}✗${NC} Failed to push wallpaper"
        return
    fi
    
    # Scan the file so it appears in gallery/media apps
    print_auto "Registering wallpaper with media scanner..."
    adb_cmd shell "am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d 'file://$device_path'" >/dev/null 2>&1
    sleep 1
    
    # Open Wallpaper settings directly
    print_auto "Opening Wallpaper settings..."
    adb_cmd shell "am start -a android.intent.action.SET_WALLPAPER" >/dev/null 2>&1
    
    echo -e "   ${GREEN}✓${NC} Wallpaper settings opened"
    
    echo ""
    echo -e "${GREEN}Beach wallpaper saved to device!${NC}"
    echo "   Location: Download/wallpaper.jpg"
    echo ""
    echo -e "   ${BOLD}TO SET AS WALLPAPER (GrapheneOS):${NC}"
    echo "   1. Go to Settings → Wallpaper & style"
    echo "   2. Tap 'More wallpapers'"
    echo "   3. Select 'My photos'"
    echo "   4. Navigate to Download folder"
    echo "   5. Select wallpaper.jpg"
    echo "   6. Choose Home/Lock/Both → Set wallpaper"
    echo ""
}

phase_6c_batch_apk_install() {
    if [[ "$ENABLE_BATCH_APK_INSTALL" != "true" ]]; then
        return
    fi
    
    print_header "PHASE 6C: Batch APK Installation"
    
    local list_file="$SCRIPT_DIR/../$BATCH_APK_LIST_FILE"
    
    if [[ ! -f "$list_file" ]]; then
        echo -e "${YELLOW}⚠ Batch APK list file not found: $list_file${NC}"
        return
    fi
    
    APK_DIR="$SCRIPT_DIR/../apks/batch"
    mkdir -p "$APK_DIR"
    
    print_auto "Processing APK list from $BATCH_APK_LIST_FILE..."
    echo ""
    
    local count=0
    local success=0
    
    while IFS= read -r line || [[ -n "$line" ]]; do
        # Skip empty lines and comments
        [[ -z "$line" ]] && continue
        [[ "$line" =~ ^[[:space:]]*# ]] && continue
        
        ((count++))
        
        # Parse format: APP_NAME | URL
        local app_name=""
        local url=""
        
        if [[ "$line" == *"|"* ]]; then
            app_name=$(echo "$line" | cut -d'|' -f1 | xargs)
            url=$(echo "$line" | cut -d'|' -f2 | xargs)
        else
            url=$(echo "$line" | xargs)
            app_name=""
        fi
        
        local filename=$(basename "$url")
        [[ "$filename" != *.apk ]] && filename="batch-$count.apk"
        
        # Display app name and filename
        if [[ -n "$app_name" ]]; then
            echo -n "[$count] $app_name ($filename)... "
        else
            echo -n "[$count] $filename... "
        fi
        
        if curl -L -s -o "$APK_DIR/$filename" "$url"; then
            echo -e "${GREEN}downloaded${NC}"
            
            if [[ -n "$app_name" ]]; then
                echo -n "    Installing $app_name... "
            else
                echo -n "    Installing... "
            fi
            
            local batch_install_output
            batch_install_output=$(adb_cmd install -r "$APK_DIR/$filename" 2>&1) || true
            if echo "$batch_install_output" | grep -q "Success"; then
                echo -e "${GREEN}✓${NC}"
                ((success++))
            else
                echo -e "${YELLOW}⚠ Failed: $batch_install_output${NC}"
            fi
        else
            echo -e "${RED}✗ Download failed${NC}"
        fi
    done < "$list_file"
    
    echo ""
    if [[ $count -eq 0 ]]; then
        echo -e "${YELLOW}No APKs in batch list${NC}"
    else
        echo -e "${GREEN}✓ Installed $success of $count APKs from batch list${NC}"
    fi
    
    # Show F-Droid configuration instructions
    echo ""
    echo -e "${CYAN}INSTALL REMAINING APPS VIA F-DROID:${NC}"
    echo ""
    echo "   Open F-Droid on your device and search for:"
    echo "   • FreeOTP+, KeePassDX, NewPipe, VLC"
    echo "   • AntennaPod, Joplin, Simple Contacts, DAVx5"
    echo ""
}

phase_7_manual_settings() {
    if [[ "$SHOW_MANUAL_SETTINGS_REMINDER" != "true" ]]; then
        echo -e "${YELLOW}Skipping manual settings reminder (disabled in config)${NC}"
        return
    fi
    
    print_header "PHASE 7: Manual Settings (On Device)"
    
    print_manual "Complete these GrapheneOS-specific settings ON YOUR DEVICE:"
    echo ""
    echo -e "   ${YELLOW}(These settings are stored in GrapheneOS custom database,${NC}"
    echo -e "   ${YELLOW} not accessible via standard Android ADB commands)${NC}"
    echo ""
    echo "   ┌───────────────────────────────────────────────────────────────────┐"
    echo "   │ SECURITY                                                          │"
    echo "   │   Settings → Security & privacy → More → Auto reboot → Disabled   │"
    echo "   ├───────────────────────────────────────────────────────────────────┤"
    echo "   │ PRIVACY                                                           │"
    echo "   │   Settings → Privacy → Save screenshot timestamp to EXIF → ON     │"
    echo "   ├───────────────────────────────────────────────────────────────────┤"
    echo "   │ EXPLOIT PROTECTION (all set to 30 minutes)                        │"
    echo "   │   Settings → Security & privacy → Exploit protection              │"
    echo "   │     - Turn off Wi-Fi automatically → 30 minutes                   │"
    echo "   │     - Turn off Bluetooth automatically → 30 minutes               │"
    echo "   │     - Turn off NFC automatically → 30 minutes                     │"
    echo "   └───────────────────────────────────────────────────────────────────┘"
    echo ""
    
    wait_for_user
}

phase_8_shizuku_setup() {
    if [[ "$SHOW_SHIZUKU_SETUP_REMINDER" != "true" ]]; then
        echo -e "${YELLOW}Skipping Shizuku setup reminder (disabled in config)${NC}"
        return
    fi
    
    print_header "PHASE 8: Start Shizuku Service"
    
    echo -e "${CYAN}This is PAIRING 2 of 2: Starting Shizuku service${NC}"
    echo ""
    
    print_auto "Attempting to start Shizuku via ADB..."
    echo ""
    
    # Try to start Shizuku service directly via ADB
    local shizuku_started=false
    
    # Method 1: Start script in standard location
    if adb_cmd shell "sh /sdcard/Android/data/moe.shizuku.privileged.api/files/start.sh" 2>/dev/null; then
        shizuku_started=true
        echo -e "${GREEN}✓ Shizuku service started via ADB${NC}"
    fi
    
    # Method 2: Try alternate path
    if [[ "$shizuku_started" == "false" ]]; then
        if adb_cmd shell "sh /storage/emulated/0/Android/data/moe.shizuku.privileged.api/files/start.sh" 2>/dev/null; then
            shizuku_started=true
            echo -e "${GREEN}✓ Shizuku service started via ADB${NC}"
        fi
    fi
    
    # Method 3: Find and run start script
    if [[ "$shizuku_started" == "false" ]]; then
        local start_script=$(adb_cmd shell "find /sdcard/Android/data/moe.shizuku.privileged.api -name 'start.sh' 2>/dev/null" | head -1 | tr -d '\r')
        if [[ -n "$start_script" ]]; then
            adb_cmd shell "sh $start_script" 2>/dev/null
            shizuku_started=true
            echo -e "${GREEN}✓ Shizuku service started via ADB${NC}"
        fi
    fi
    
    if [[ "$shizuku_started" == "true" ]]; then
        echo ""
        echo -e "${GREEN}Shizuku started automatically! No manual pairing needed.${NC}"
        echo ""
        echo "   Verify on device: Open Shizuku app → Should show 'Shizuku is running'"
        echo ""
        echo "   ┌─────────────────────────────────────────────────────────────────┐"
        echo "   │ NOTE: After device REBOOT, run this to restart Shizuku:         │"
        echo "   │                                                                 │"
        echo "   │   adb shell sh /sdcard/Android/data/moe.shizuku.privileged.api/files/start.sh │"
        echo "   │                                                                 │"
        echo "   │ Or: ./scripts/00-complete-setup.sh reboot                       │"
        echo "   └─────────────────────────────────────────────────────────────────┘"
    else
        echo -e "${YELLOW}Could not start Shizuku automatically. Manual pairing required:${NC}"
        echo ""
        echo "   1. Go to Settings → System → Developer options → Wireless debugging"
        echo "   2. Tap 'Pair device with pairing code'"
        echo "   3. Open Shizuku app → Tap 'Start via Wireless debugging'"
        echo "   4. Enter the pairing code"
        echo "   5. Wait for 'Shizuku is running'"
    fi
    
    echo ""
    echo "   Also set: Settings → Apps → Shizuku → Battery → Unrestricted"
    echo ""
    
    wait_for_user
}

phase_9_aurora_setup() {
    if [[ "$SHOW_AURORA_SETUP_REMINDER" != "true" ]]; then
        echo -e "${YELLOW}Skipping Aurora Store setup reminder (disabled in config)${NC}"
        return
    fi
    
    print_header "PHASE 9: Aurora Store Setup (On Device)"
    
    echo -e "${RED}┌─────────────────────────────────────────────────────────────────┐${NC}"
    echo -e "${RED}│ IMPORTANT: Shizuku must be RUNNING before this step!            │${NC}"
    echo -e "${RED}│                                                                 │${NC}"
    echo -e "${RED}│ If you skipped Phase 8, go back and start Shizuku first.        │${NC}"
    echo -e "${RED}│ Aurora Store will show 'Shizuku not set up' if it's not running.│${NC}"
    echo -e "${RED}└─────────────────────────────────────────────────────────────────┘${NC}"
    echo ""
    echo -e "${CYAN}Some permissions were granted automatically. These require manual action:${NC}"
    echo ""
    print_manual "STEP 1: Grant remaining permissions when Aurora Store opens:"
    echo ""
    echo "   [ ] Installer Permission → Tap to enable"
    echo "   [ ] External Storage Manager → Tap → Enable 'Allow access to manage all files'"
    echo "   [ ] App Links → Tap → Enable 'Open supported links'"
    echo "   (Notifications & Background Downloads were granted automatically)"
    echo ""
    print_manual "STEP 2: Configure Aurora Store:"
    echo ""
    echo "   1. Complete initial setup (Anonymous login recommended)"
    echo "   2. Go to Settings → Installation"
    echo "   3. Tap 'Installation method'"
    echo "   4. Select 'Shizuku' (only works if Shizuku shows 'Running')"
    echo "   5. Grant permission when Shizuku prompts"
    echo ""
    echo "   ┌─────────────────────────────────────────────────────────────────┐"
    echo "   │ ENABLE AUTO-UPDATES                                             │"
    echo "   │   Aurora Store → Settings → Updates                             │"
    echo "   │     - Check for updates automatically → ON                      │"
    echo "   │     - Install updates automatically → ON                        │"
    echo "   └─────────────────────────────────────────────────────────────────┘"
    echo ""
    
    wait_for_user
}

show_completion() {
    print_header "Setup Complete!"
    
    echo -e "${GREEN}✓ All automated steps completed${NC}"
    echo -e "${GREEN}✓ Core APKs installed: F-Droid, Shizuku, Aurora Store, Obtainium${NC}"
    echo ""
    echo "   See config/recommended-apps.txt for apps to install via F-Droid/Aurora"
    echo ""
    
    echo -e "${YELLOW}NOTE: If you reboot your phone later, Shizuku will stop.${NC}"
    echo "   To restart it: ./scripts/00-complete-setup.sh reboot"
    echo ""
}

run_reboot_reconnect() {
    print_header "Post-Reboot Reconnection"
    
    print_manual "ON YOUR DEVICE:"
    echo ""
    echo "   1. Settings → Developer options → Wireless debugging → Toggle ON"
    echo "   2. Note the main IP:port"
    echo "   3. Tap 'Pair device with pairing code'"
    echo "   4. Note the pairing IP:port and code"
    echo ""
    
    wait_for_user
    
    phase_2_pair_device
    phase_3_connect
    
    print_header "Reconnected! Starting Shizuku..."
    
    # Try to start Shizuku automatically
    if adb_cmd shell "sh /sdcard/Android/data/moe.shizuku.privileged.api/files/start.sh" 2>/dev/null; then
        echo -e "${GREEN}✓ Shizuku service started automatically${NC}"
        echo ""
        echo "   Verify: Open Shizuku app → Should show 'Shizuku is running'"
    else
        echo -e "${YELLOW}Could not auto-start Shizuku. Start manually:${NC}"
        echo ""
        echo "   On device: Open Shizuku → Start via Wireless debugging → Enter new pairing code"
    fi
    echo ""
}

# Check for ADB
check_adb() {
    if ! command -v adb &> /dev/null; then
        echo -e "${RED}ERROR: adb not found${NC}"
        echo ""
        echo "Install ADB:"
        echo "  macOS:   brew install android-platform-tools"
        echo "  Linux:   sudo apt install android-tools-adb"
        echo "  Windows: Download from developer.android.com"
        exit 1
    fi
}

# Main menu
show_menu() {
    echo ""
    echo -e "${BOLD}Select an option:${NC}"
    echo ""
    echo "  1) Full setup (first time)"
    echo "  2) Full setup (skip wireless - already connected)"
    echo "  3) Reconnect after reboot"
    echo "  4) Show what will be configured"
    echo "  5) Apply settings only (already connected)"
    echo "  6) Download & install APKs only"
    echo "  7) Exit"
    echo ""
    echo -n "Choice [1-7]: "
}

# Main
main() {
    check_adb
    
    case "${1:-}" in
        reboot|reconnect)
            run_reboot_reconnect
            exit 0
            ;;
        settings)
            detect_device
            phase_4_apply_settings
            phase_6b_set_wallpaper
            exit 0
            ;;
        wallpaper)
            detect_device
            phase_6b_set_wallpaper
            exit 0
            ;;
        apps)
            detect_device
            phase_5_download_apks
            phase_6_install_apks
            phase_6c_batch_apk_install
            exit 0
            ;;
        info|show)
            show_overview
            show_settings_summary
            show_apps_summary
            exit 0
            ;;
        skip-wireless|connected)
            show_settings_summary
            show_apps_summary
            wait_for_user
            detect_device
            phase_4_apply_settings
            phase_5_download_apks
            phase_6_install_apks
            phase_6b_set_wallpaper
            phase_6c_batch_apk_install
            phase_7_manual_settings
            phase_8_shizuku_setup
            phase_9_aurora_setup
            show_completion
            exit 0
            ;;
    esac
    
    show_overview
    show_menu
    read -r choice
    
    case "$choice" in
        1)
            show_settings_summary
            show_apps_summary
            wait_for_user
            phase_1_enable_wireless_debugging
            phase_2_pair_device
            phase_3_connect
            phase_4_apply_settings
            phase_5_download_apks
            phase_6_install_apks
            phase_6b_set_wallpaper
            phase_6c_batch_apk_install
            phase_7_manual_settings
            phase_8_shizuku_setup
            phase_9_aurora_setup
            show_completion
            ;;
        2)
            show_settings_summary
            show_apps_summary
            wait_for_user
            detect_device
            phase_4_apply_settings
            phase_5_download_apks
            phase_6_install_apks
            phase_6b_set_wallpaper
            phase_6c_batch_apk_install
            phase_7_manual_settings
            phase_8_shizuku_setup
            phase_9_aurora_setup
            show_completion
            ;;
        3)
            run_reboot_reconnect
            ;;
        4)
            show_settings_summary
            show_apps_summary
            ;;
        5)
            detect_device
            phase_4_apply_settings
            phase_6b_set_wallpaper
            ;;
        6)
            detect_device
            phase_5_download_apks
            phase_6_install_apks
            phase_6c_batch_apk_install
            ;;
        7)
            echo "Exiting."
            exit 0
            ;;
        *)
            echo "Invalid choice"
            exit 1
            ;;
    esac
}

main "$@"
