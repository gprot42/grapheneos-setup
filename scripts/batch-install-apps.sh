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

echo -e "${BLUE}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║         BATCH APP INSTALLER FOR GRAPHENEOS                 ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""

# Check ADB connection
if ! adb devices | grep -q "device$"; then
    echo -e "${RED}No device connected. Please connect via USB and enable USB debugging.${NC}"
    exit 1
fi

echo -e "${GREEN}Device connected. Resuming batch install...${NC}"
echo ""

SUCCESS=0
FAILED=0
SKIPPED=0

# Check if app is already installed
is_installed() {
    local p
    for p in "$@"; do
        [[ -z "$p" ]] && continue
        if adb shell pm list packages "$p" 2>/dev/null | grep -q "^package:${p}$"; then
            return 0
        fi
    done
    return 1
}

# Retry wrapper
with_retry() {
    local max_attempts=3
    local attempt=1
    local cmd="$@"
    while [ $attempt -le $max_attempts ]; do
        if eval "$cmd"; then return 0; fi
        echo -n -e "${YELLOW}(retry $attempt)... ${NC}"
        sleep 2
        ((attempt++))
    done
    return 1
}

# Install Generic APK
install_url() {
    local pkg="$1"
    local name="$2"
    local url="$3"
    local apk_path="$APK_CACHE/${pkg}.apk"
    local alt_pkg="${4:-}"
    
    if is_installed "$pkg" "$alt_pkg"; then
        echo -e "${GREEN}✓${NC} $name ${YELLOW}(installed)${NC}"
        ((SKIPPED++))
        return 0
    fi
    
    echo -n -e "${GREEN}[DL]${NC} $name... "
    
    if [[ ! -f "$apk_path" ]] || [[ ! -s "$apk_path" ]]; then
        echo -n "downloading... "
        if with_retry "curl -sL -H 'User-Agent: Mozilla/5.0' --connect-timeout 30 --max-time 600 '$url' -o '$apk_path'"; then
            :
        else
            echo -e "${RED}failed${NC}"
            rm -f "$apk_path"
            ((FAILED++))
            return 1
        fi
    fi
    
    echo -n "installing... "
    if adb install -r "$apk_path" >/dev/null 2>&1; then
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
        echo -e "${GREEN}✓${NC} $name ${YELLOW}(installed)${NC}"
        ((SKIPPED++))
        return 0
    fi
    
    echo -n -e "${BLUE}[Aptoide]${NC} $name... "
    
    if [[ ! -f "$apk_path" ]] || [[ ! -s "$apk_path" ]]; then
        echo -n "fetching link... "
        
        # Use Aptoide Search API to get direct link (Updated extraction logic)
        local api_url="https://ws2.aptoide.com/api/7/apps/search?query=${pkg}&limit=1"
        # Grep for https url inside quotes, specifically from pool.apk.aptoide.com or similar
        local direct_url=$(curl -s "$api_url" | grep -o 'https://[^"]*\.apk' | head -1)
        
        if [[ -z "$direct_url" ]]; then
            echo -e "${RED}not found${NC}"
            ((FAILED++))
            return 1
        fi
        
        echo -n "downloading... "
        if with_retry "curl -sL -H 'User-Agent: Mozilla/5.0' --connect-timeout 60 '$direct_url' -o '$apk_path'"; then
            :
        else
            echo -e "${RED}failed${NC}"
            rm -f "$apk_path"
            ((FAILED++))
            return 1
        fi
        sleep 1 # Avoid rate limits
    fi
    
    echo -n "installing... "
    if adb install -r "$apk_path" >/dev/null 2>&1; then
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
        echo -e "${GREEN}✓${NC} $name ${YELLOW}(installed)${NC}"
        ((SKIPPED++))
        return 0
    fi
    
    # Check if apkeep is installed
    if ! command -v apkeep &>/dev/null && [[ ! -x "${HOME}/.cargo/bin/apkeep" ]]; then
        echo -e "${RED}[APKeep]${NC} $name... ${RED}apkeep not installed${NC}"
        ((FAILED++))
        return 1
    fi
    local APKEEP="${HOME}/.cargo/bin/apkeep"
    
    echo -n -e "${BLUE}[APKeep]${NC} $name... "
    
    # Check if we already have the APK or extracted splits
    if [[ -f "$apk_path" ]] && [[ -s "$apk_path" ]]; then
        echo -n "installing... "
        if adb install -r "$apk_path" >/dev/null 2>&1; then
            echo -e "${GREEN}done${NC}"
            ((SUCCESS++))
            return 0
        fi
    elif [[ -d "$split_dir" ]]; then
        echo -n "installing splits... "
        if adb install-multiple "$split_dir"/*.apk >/dev/null 2>&1; then
            echo -e "${GREEN}done${NC}"
            ((SUCCESS++))
            return 0
        fi
    fi
    
    echo -n "downloading... "
    
    # Download using apkeep (defaults to APKPure source)
    if ! "$APKEEP" -a "$pkg" "$APK_CACHE/" >/dev/null 2>&1; then
        echo -e "${RED}not found${NC}"
        ((FAILED++))
        return 1
    fi
    
    # Handle XAPK (split APK bundle) vs regular APK
    if [[ -f "$xapk_path" ]]; then
        echo -n "extracting splits... "
        mkdir -p "$split_dir"
        unzip -qo "$xapk_path" "*.apk" -d "$split_dir/" 2>/dev/null
        rm -f "$xapk_path"
        
        echo -n "installing... "
        if adb install-multiple "$split_dir"/*.apk >/dev/null 2>&1; then
            echo -e "${GREEN}done${NC}"
            ((SUCCESS++))
        else
            echo -e "${RED}install failed${NC}"
            ((FAILED++))
        fi
    elif [[ -f "$apk_path" ]]; then
        echo -n "installing... "
        if adb install -r "$apk_path" >/dev/null 2>&1; then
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
    
    if is_installed "$pkg" "$alt_pkg"; then
        echo -e "${GREEN}✓${NC} $name ${YELLOW}(installed)${NC}"
        ((SKIPPED++))
        return 0
    fi
    
    echo -n -e "${BLUE}[GitHub]${NC} $name... "
    
    if [[ ! -f "$apk_path" ]] || [[ ! -s "$apk_path" ]]; then
        echo -n "checking release... "
        # Updated: Use /releases (list) instead of /latest to catch betas/prereleases if latest is empty
        local release_url=$(curl -sL "https://api.github.com/repos/${repo}/releases" | \
            grep -o "\"browser_download_url\": \"[^\"]*${pattern}[^\"]*\"" | head -1 | cut -d'"' -f4)
            
        if [[ -n "$release_url" ]]; then
            echo -n "downloading... "
            if with_retry "curl -sL -H 'User-Agent: Mozilla/5.0' '$release_url' -o '$apk_path'"; then
                :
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
    if adb install -r "$apk_path" >/dev/null 2>&1; then
        echo -e "${GREEN}done${NC}"
        ((SUCCESS++))
    else
        echo -e "${RED}install failed${NC}"
        rm -f "$apk_path"
        ((FAILED++))
    fi
}

# Open Aurora Store for apps requiring Play Store arm64 builds
# (Not available on APKPure/Aptoide with correct architecture)
install_aurora() {
    local pkg="$1"
    local name="$2"
    
    if is_installed "$pkg"; then
        echo -e "${GREEN}✓${NC} $name ${YELLOW}(installed)${NC}"
        ((SKIPPED++))
        return 0
    fi
    
    echo -n -e "${YELLOW}[Aurora]${NC} $name... "
    
    # Check if Aurora Store is installed
    if ! adb shell pm list packages com.aurora.store | grep -q "com.aurora.store"; then
        echo -e "${RED}Aurora Store not installed${NC}"
        ((FAILED++))
        return 1
    fi
    
    # Open Aurora Store to the app's page using explicit component
    if adb shell am start -n com.aurora.store/.MainActivity -a android.intent.action.VIEW -d "market://details?id=${pkg}" 2>&1 | grep -q "Starting"; then
        echo -e "${CYAN}opened in Aurora Store - tap Install${NC}"
        sleep 2  # Give time for Aurora Store to load
    else
        echo -e "${RED}failed to open Aurora Store${NC}"
        ((FAILED++))
    fi
}

# ============================================
# FOSS APPS
# ============================================
echo -e "${GREEN}=== FOSS APPS ===${NC}"
install_url "org.thoughtcrime.securesms" "Signal" "https://updates.signal.org/android/latest.apk"
install_github "network.loki.messenger" "Session" "oxen-io/session-android" "universal"
install_github "org.schabi.newpipe" "NewPipe" "TeamNewPipe/NewPipe" ".apk"
install_github "com.brave.browser" "Brave" "brave/brave-browser" "Monoarm64.apk"
install_github "net.cozic.joplin" "Joplin" "laurent22/joplin-android" ".apk"
install_github "com.kunzisoft.keepass.libre" "KeePassDX" "Kunzisoft/KeePassDX" ".apk" "com.kunzisoft.keepass.free"
install_url "net.osmand.plus" "OsmAnd" "https://download.osmand.net/latest-night-build/OsmAnd-default.apk" "net.osmand.dev"
install_github "org.audiobookshelf.app" "Audiobookshelf" "advplyr/audiobookshelf-app" "app-release.apk" "com.audiobookshelf.app"

# ============================================
# PROPRIETARY APPS (Aptoide API)
# ============================================
echo -e "\n${GREEN}=== PROPRIETARY APPS ===${NC}"

# Official Sources
install_url "com.whatsapp" "WhatsApp" "https://web.whatsapp.com/android/current/WhatsApp.apk"

# VLC - use official arm64 build
install_url "org.videolan.vlc" "VLC" "https://get.videolan.org/vlc-android/3.6.5/VLC-Android-3.6.5-arm64-v8a.apk"

# Aptoide API (Direct downloads)
install_aptoide "org.thunderdog.challegram" "Telegram X"
install_aptoide "com.discord" "Discord"
install_aptoide "com.ubercab" "Uber"
install_aptoide "com.google.android.inputmethod.latin" "Gboard"
install_aptoide "com.touchtype.swiftkey" "SwiftKey"
install_aptoide "com.expressvpn.vpn" "ExpressVPN"
install_aptoide "com.google.android.GoogleCamera" "Pixel Camera"
install_aptoide "com.deepl.mobiletranslator" "DeepL"
install_aptoide "com.microsoft.translator" "Microsoft Translator"
install_aptoide "com.coingecko.coingeckoapp" "CoinGecko"
install_aptoide "com.dbs.sg.dbsmbanking" "DBS Digibank"
install_aptoide "com.yoc.swiss.swiss" "Swiss Airlines"

# APKPure via apkeep (for apps with wrong arch in Aptoide or not available)
install_apkeep "com.skype.raider" "Skype"
install_apkeep "com.prioritypass3" "Priority Pass"
install_apkeep "org.fedorahosted.freeotp" "FreeOTP"
install_apkeep "com.google.android.apps.recorder" "Voice Recorder"
install_apkeep "com.roon.mobile" "Roon"
install_apkeep "ur7OWf.mobile" "ITA Airways"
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
# AURORA STORE (apps needing Play Store arm64 builds)
# ============================================
echo -e "\n${GREEN}=== AURORA STORE (manual install) ===${NC}"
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
