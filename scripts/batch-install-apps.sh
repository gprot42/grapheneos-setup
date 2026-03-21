#!/bin/bash
# Batch App Install Script for GrapheneOS
# Downloads APKs from trusted sources (GitHub/Aptoide API) and installs via ADB

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APK_CACHE="$SCRIPT_DIR/../apks/cache"
mkdir -p "$APK_CACHE"

# Detect connected device for targeted adb commands
ADB_DEVICE=""
_detect_device() {
    local devices
    devices=$(adb devices | grep -v "List" | grep "device$" | awk '{print $1}')
    local count
    count=$(echo "$devices" | grep -c . 2>/dev/null || echo 0)
    if [[ $count -eq 1 ]]; then
        ADB_DEVICE=$(echo "$devices" | head -1)
    elif [[ $count -gt 1 ]]; then
        # Prefer wireless (IP) device
        ADB_DEVICE=$(echo "$devices" | grep -E "^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:" | head -1)
        [[ -z "$ADB_DEVICE" ]] && ADB_DEVICE=$(echo "$devices" | head -1)
    fi
}

adb_run() {
    if [[ -n "$ADB_DEVICE" ]]; then
        adb -s "$ADB_DEVICE" "$@"
    else
        adb "$@"
    fi
}

echo -e "${BLUE}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║         BATCH APP INSTALLER FOR GRAPHENEOS                 ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""

# Check ADB connection
if ! adb devices | grep -q "device$"; then
    echo -e "${RED}No device connected. Please connect via USB and enable USB debugging.${NC}"
    exit 1
fi

_detect_device
echo -e "${GREEN}Device connected. Resuming batch install...${NC}"
[[ -n "$ADB_DEVICE" ]] && echo -e "  Using device: ${CYAN}$ADB_DEVICE${NC}"
echo ""

SUCCESS=0
FAILED=0
SKIPPED=0

# Check if app is already installed
is_installed() {
    local p
    for p in "$@"; do
        [[ -z "$p" ]] && continue
        if adb_run shell pm list packages "$p" 2>/dev/null | grep -q "^package:${p}$"; then
            return 0
        fi
    done
    return 1
}

# Retry wrapper - takes a function name + args, not a string to eval
# Usage: with_retry_curl <url> <output_path>
with_retry_curl() {
    local url="$1"
    local out="$2"
    local max_attempts=3
    local attempt=1
    while [ $attempt -le $max_attempts ]; do
        if curl -sL -H 'User-Agent: Mozilla/5.0' --connect-timeout 30 --max-time 600 "$url" -o "$out"; then
            return 0
        fi
        echo -n -e "${YELLOW}(retry $attempt)... ${NC}"
        sleep 2
        ((attempt++))
    done
    return 1
}

# Show file size helper
_show_size() {
    local path="$1"
    local fsize
    fsize=$(du -sh "$path" 2>/dev/null | cut -f1)
    echo -n "(${fsize}) "
}

# Run adb install and check for Success in output
_adb_install() {
    local apk_path="$1"
    local install_out
    install_out=$(adb_run install -r "$apk_path" 2>&1) || true
    if echo "$install_out" | grep -q "Success"; then
        return 0
    else
        # Extract error code if present
        local err
        err=$(echo "$install_out" | grep -o 'INSTALL_[A-Z_]*' | head -1)
        if [[ -n "$err" ]]; then
            echo -n "[$err] "
        else
            # Show last meaningful line of output
            local last
            last=$(echo "$install_out" | grep -v "^$\|Performing Streamed" | tail -1)
            [[ -n "$last" ]] && echo -n "[${last}] "
        fi
        return 1
    fi
}

# Run adb install-multiple and check for Success
_adb_install_multiple() {
    local install_out
    install_out=$(adb_run install-multiple "$@" 2>&1) || true
    if echo "$install_out" | grep -q "Success"; then
        return 0
    else
        local err
        err=$(echo "$install_out" | grep -o 'INSTALL_[A-Z_]*' | head -1)
        [[ -n "$err" ]] && echo -n "[$err] "
        return 1
    fi
}

# Install Generic APK
install_url() {
    local pkg="$1"
    local name="$2"
    local url="$3"
    local apk_path="$APK_CACHE/${pkg}.apk"
    local alt_pkg="${4:-}"

    if is_installed "$pkg" "$alt_pkg"; then
        echo -e "${GREEN}✓${NC} $name ${YELLOW}(already installed)${NC}"
        ((SKIPPED++))
        return 0
    fi

    echo -n -e "${GREEN}[DL]${NC} $name... "

    if [[ ! -f "$apk_path" ]] || [[ ! -s "$apk_path" ]]; then
        echo -n "downloading... "
        if with_retry_curl "$url" "$apk_path"; then
            _show_size "$apk_path"
            if ! file "$apk_path" 2>/dev/null | grep -q "Zip\|Android"; then
                echo -e "${RED}invalid (not an APK)${NC}"
                rm -f "$apk_path"
                ((FAILED++))
                return 1
            fi
        else
            echo -e "${RED}download failed${NC}"
            rm -f "$apk_path"
            ((FAILED++))
            return 1
        fi
    fi

    echo -n "installing... "
    if _adb_install "$apk_path"; then
        echo -e "${GREEN}done${NC}"
        ((SUCCESS++))
    else
        echo -e "${RED}install failed${NC}"
        rm -f "$apk_path"
        ((FAILED++))
    fi
}

# Install from Aptoide API (Reliable for proprietary)
install_aptoide() {
    local pkg="$1"
    local name="$2"
    local apk_path="$APK_CACHE/${pkg}.apk"
    local alt_pkg="${3:-}"

    if is_installed "$pkg" "$alt_pkg"; then
        echo -e "${GREEN}✓${NC} $name ${YELLOW}(already installed)${NC}"
        ((SKIPPED++))
        return 0
    fi

    echo -n -e "${BLUE}[Aptoide]${NC} $name... "

    if [[ ! -f "$apk_path" ]] || [[ ! -s "$apk_path" ]]; then
        echo -n "fetching link... "

        local api_url="https://ws2.aptoide.com/api/7/apps/search?query=${pkg}&limit=1"
        local direct_url
        direct_url=$(curl -s "$api_url" | grep -o 'https://[^"]*\.apk' | head -1)

        if [[ -z "$direct_url" ]]; then
            echo -e "${RED}not found${NC}"
            ((FAILED++))
            return 1
        fi

        echo -n "downloading... "
        if with_retry_curl "$direct_url" "$apk_path"; then
            _show_size "$apk_path"
            if ! file "$apk_path" 2>/dev/null | grep -q "Zip\|Android"; then
                echo -e "${RED}invalid (not an APK)${NC}"
                rm -f "$apk_path"
                ((FAILED++))
                return 1
            fi
            # Validate package name
            local actual_pkg
            actual_pkg=$(aapt dump badging "$apk_path" 2>/dev/null | grep "^package:" | grep -o "name='[^']*'" | cut -d"'" -f2)
            if [[ -n "$actual_pkg" && "$actual_pkg" != "$pkg" ]]; then
                echo -e "${RED}wrong app (got $actual_pkg)${NC}"
                rm -f "$apk_path"
                ((FAILED++))
                return 1
            fi
        else
            echo -e "${RED}download failed${NC}"
            rm -f "$apk_path"
            ((FAILED++))
            return 1
        fi
        sleep 1 # Avoid rate limits
    fi

    echo -n "installing... "
    if _adb_install "$apk_path"; then
        echo -e "${GREEN}done${NC}"
        ((SUCCESS++))
    else
        echo -e "${RED}install failed${NC}"
        ((FAILED++))
    fi
}

# Install from APKPure via apkeep (EFF tool - downloads arm64 APKs)
install_apkeep() {
    local pkg="$1"
    local name="$2"
    local apk_path="$APK_CACHE/${pkg}.apk"
    local xapk_path="$APK_CACHE/${pkg}.xapk"
    local split_dir="$APK_CACHE/${pkg}_splits"
    local alt_pkg="${3:-}"

    if is_installed "$pkg" "$alt_pkg"; then
        echo -e "${GREEN}✓${NC} $name ${YELLOW}(already installed)${NC}"
        ((SKIPPED++))
        return 0
    fi

    # Check if apkeep is installed
    local APKEEP
    if command -v apkeep &>/dev/null; then
        APKEEP="apkeep"
    elif [[ -x "${HOME}/.cargo/bin/apkeep" ]]; then
        APKEEP="${HOME}/.cargo/bin/apkeep"
    else
        echo -e "${RED}[APKeep]${NC} $name... ${RED}apkeep not installed${NC}"
        ((FAILED++))
        return 1
    fi

    echo -n -e "${BLUE}[APKeep]${NC} $name... "

    # Check if we already have the APK or extracted splits (clear stale cache)
    if [[ -f "$apk_path" ]] && [[ -s "$apk_path" ]]; then
        echo -n "installing (cached)... "
        if _adb_install "$apk_path"; then
            echo -e "${GREEN}done${NC}"
            ((SUCCESS++))
            return 0
        else
            echo -n "cache stale, re-downloading... "
            rm -f "$apk_path"
        fi
    elif [[ -d "$split_dir" ]]; then
        echo -n "installing splits (cached)... "
        if _adb_install_multiple "$split_dir"/*.apk; then
            echo -e "${GREEN}done${NC}"
            ((SUCCESS++))
            return 0
        else
            echo -n "cache stale, re-downloading... "
            rm -rf "$split_dir"
        fi
    fi

    echo -n "downloading... "

    # Download using apkeep (defaults to APKPure source)
    "$APKEEP" -a "$pkg" "$APK_CACHE/" 2>/dev/null || true
    # apkeep exits 0 even on failure; check if file was actually created
    if [[ ! -f "$apk_path" ]] && [[ ! -f "$xapk_path" ]]; then
        echo -e "${RED}not found${NC}"
        ((FAILED++))
        return 1
    fi

    # Validate package name of downloaded APK (catch wrong-app downloads)
    if [[ -f "$apk_path" ]]; then
        local actual_pkg
        actual_pkg=$(aapt dump badging "$apk_path" 2>/dev/null | grep "^package:" | grep -o "name='[^']*'" | cut -d"'" -f2)
        if [[ -n "$actual_pkg" && "$actual_pkg" != "$pkg" ]]; then
            echo -e "${RED}wrong app downloaded (got $actual_pkg, expected $pkg)${NC}"
            rm -f "$apk_path"
            ((FAILED++))
            return 1
        fi
    fi

    # Handle XAPK (split APK bundle) vs regular APK
    if [[ -f "$xapk_path" ]]; then
        echo -n "extracting splits... "
        mkdir -p "$split_dir"
        unzip -qo "$xapk_path" "*.apk" -d "$split_dir/" 2>/dev/null
        rm -f "$xapk_path"

        echo -n "installing... "
        if _adb_install_multiple "$split_dir"/*.apk; then
            echo -e "${GREEN}done${NC}"
            ((SUCCESS++))
        else
            echo -e "${RED}install failed${NC}"
            ((FAILED++))
        fi
    elif [[ -f "$apk_path" ]]; then
        _show_size "$apk_path"
        echo -n "installing... "
        if _adb_install "$apk_path"; then
            echo -e "${GREEN}done${NC}"
            ((SUCCESS++))
        else
            echo -e "${RED}install failed${NC}"
            ((FAILED++))
        fi
    else
        echo -e "${RED}download failed${NC}"
        ((FAILED++))
    fi
}

# Install from GitHub Release
install_github() {
    local pkg="$1"
    local name="$2"
    local repo="$3"
    local pattern="${4:-.apk}"
    local apk_path="$APK_CACHE/${pkg}.apk"
    local alt_pkg="${5:-}"
    local release_type="${6:-list}"  # "latest" for stable, "list" for all releases

    if is_installed "$pkg" "$alt_pkg"; then
        echo -e "${GREEN}✓${NC} $name ${YELLOW}(already installed)${NC}"
        ((SKIPPED++))
        return 0
    fi

    echo -n -e "${BLUE}[GitHub]${NC} $name... "

    if [[ ! -f "$apk_path" ]] || [[ ! -s "$apk_path" ]]; then
        echo -n "checking release... "
        local api_endpoint
        if [[ "$release_type" == "latest" ]]; then
            api_endpoint="https://api.github.com/repos/${repo}/releases/latest"
        else
            api_endpoint="https://api.github.com/repos/${repo}/releases"
        fi
        local release_url
        release_url=$(curl -sL "$api_endpoint" | \
            grep -o "\"browser_download_url\": \"[^\"]*${pattern}[^\"]*\"" | head -1 | cut -d'"' -f4)

        if [[ -n "$release_url" ]]; then
            echo -n "downloading... "
            if with_retry_curl "$release_url" "$apk_path"; then
                _show_size "$apk_path"
                if ! file "$apk_path" 2>/dev/null | grep -q "Zip\|Android"; then
                    echo -e "${RED}invalid (not an APK)${NC}"
                    rm -f "$apk_path"
                    ((FAILED++))
                    return 1
                fi
            else
                echo -e "${RED}download failed${NC}"
                rm -f "$apk_path"
                ((FAILED++))
                return 1
            fi
        else
            echo -e "${RED}release not found${NC}"
            ((FAILED++))
            return 1
        fi
    fi

    echo -n "installing... "
    if _adb_install "$apk_path"; then
        echo -e "${GREEN}done${NC}"
        ((SUCCESS++))
    else
        echo -e "${RED}install failed${NC}"
        rm -f "$apk_path"
        ((FAILED++))
    fi
}

# Open Aurora Store for apps requiring Play Store arm64 builds
install_aurora() {
    local pkg="$1"
    local name="$2"

    if is_installed "$pkg"; then
        echo -e "${GREEN}✓${NC} $name ${YELLOW}(already installed)${NC}"
        ((SKIPPED++))
        return 0
    fi

    echo -n -e "${YELLOW}[Aurora]${NC} $name... "

    # Check if Aurora Store is installed
    if ! adb_run shell pm list packages com.aurora.store | grep -q "com.aurora.store"; then
        echo -e "${RED}Aurora Store not installed${NC}"
        ((FAILED++))
        return 1
    fi

    # Open Aurora Store to the app's page
    if adb_run shell am start -n com.aurora.store/.MainActivity -a android.intent.action.VIEW -d "market://details?id=${pkg}" 2>&1 | grep -q "Starting"; then
        echo -e "${CYAN}opened in Aurora Store - tap Install${NC}"
        sleep 2
    else
        echo -e "${RED}failed to open Aurora Store${NC}"
        ((FAILED++))
    fi
}

# ============================================
# FOSS APPS
# ============================================
echo -e "${GREEN}=== FOSS APPS ===${NC}"
SIGNAL_URL=$(curl -s "https://updates.signal.org/android/latest.json" 2>/dev/null | grep -o '"url":"[^"]*"' | cut -d'"' -f4)
install_url "org.thoughtcrime.securesms" "Signal" "${SIGNAL_URL:-https://updates.signal.org/android/Signal-Android-website-prod-universal-release-8.3.4.apk}"
install_github "network.loki.messenger" "Session" "oxen-io/session-android" "universal.apk"
install_github "org.schabi.newpipe" "NewPipe" "TeamNewPipe/NewPipe" ".apk"
install_github "com.brave.browser" "Brave (stable)" "brave/brave-browser" "BraveMonoarm64.apk" "" "latest"
install_github "com.brave.browser_nightly" "Brave Nightly" "brave/brave-browser" "BraveMonoarm64.apk"
install_github "net.cozic.joplin" "Joplin" "laurent22/joplin-android" ".apk"
install_github "com.kunzisoft.keepass.libre" "KeePassDX" "Kunzisoft/KeePassDX" ".apk" "com.kunzisoft.keepass.free"
install_url "net.osmand.plus" "OsmAnd" "https://download.osmand.net/latest-night-build/OsmAnd-default.apk" "net.osmand.dev"
install_github "org.audiobookshelf.app" "Audiobookshelf" "advplyr/audiobookshelf-app" "app-release.apk" "com.audiobookshelf.app"

# ============================================
# PROPRIETARY APPS
# ============================================
echo -e "\n${GREEN}=== PROPRIETARY APPS ===${NC}"

# VLC - use apkeep to get correct arm64 build from APKPure
install_apkeep "org.videolan.vlc" "VLC"

# Aptoide API (Direct downloads)
install_apkeep "org.thunderdog.challegram" "Telegram X"
install_apkeep "com.ubercab" "Uber"
install_aptoide "com.google.android.inputmethod.latin" "Gboard"
install_aptoide "com.touchtype.swiftkey" "SwiftKey"
install_aptoide "com.google.android.GoogleCamera" "Pixel Camera"
install_apkeep "com.deepl.mobiletranslator" "DeepL"
install_aptoide "com.microsoft.translator" "Microsoft Translator"
install_aptoide "com.coingecko.coingeckoapp" "CoinGecko"
install_aptoide "com.dbs.sg.dbsmbanking" "DBS Digibank"
install_aptoide "com.yoc.swiss.swiss" "Swiss Airlines"

# APKPure via apkeep (for apps with wrong arch in Aptoide or not available)
install_apkeep "com.prioritypass3" "Priority Pass"
install_apkeep "org.fedorahosted.freeotp" "FreeOTP"
install_apkeep "com.google.android.apps.recorder" "Voice Recorder"
install_apkeep "com.roon.mobile" "Roon"
install_apkeep "de.danoeh.antennapod" "AntennaPod"
install_apkeep "org.cromite.cromite" "Cromite"
install_apkeep "com.neutroncode.mpeval" "Neutron Player"
install_apkeep "com.cardsapp.android" "Cards Wallet"
install_apkeep "com.easilydo.mail" "Edison Mail"
install_apkeep "com.grabtaxi.passenger" "Grab"

# Installers
install_apkeep "com.apkpure.aegon" "APKPure App"
install_apkeep "com.wuliang.xapkinstaller" "XAPK Installer"

# ============================================
# AURORA STORE (requires manual tap to install)
# ============================================
echo -e "\n${GREEN}=== AURORA STORE (tap Install on device) ===${NC}"
install_aurora "com.discord" "Discord"
install_aurora "com.whatsapp" "WhatsApp"
install_aurora "com.expressvpn.vpn" "ExpressVPN"
install_aurora "com.ita.airways" "ITA Airways"
install_aurora "ch.sbb.mobile.android.b2c" "SBB Mobile"
install_aurora "com.amadeus.merci.client.ui" "Singapore Airlines"

# ============================================
# MANUAL INSTALL REQUIRED (via Aurora Store on device)
# ============================================
# Additional apps not available via any automated source:
# - UBS Twint (not on APKPure)
# - Trenitalia (not on APKPure)

echo ""
echo -e "${GREEN}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║                    BATCH INSTALL COMPLETE                  ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "Results: ${GREEN}$SUCCESS installed${NC} | ${YELLOW}$SKIPPED already installed${NC} | ${RED}$FAILED failed${NC}"
echo ""
