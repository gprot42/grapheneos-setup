#!/bin/bash
set -e

echo "================================================"
echo "GrapheneOS Post-Reboot Script"
echo "================================================"
echo ""
echo "This script helps reconnect after device reboot."
echo ""

if [[ -z "$1" ]]; then
    echo "Usage: $0 <device-ip:port>"
    echo ""
    echo "Steps:"
    echo "  1. On device: Settings → Developer options → Wireless debugging → ON"
    echo "  2. On device: Tap 'Pair device with pairing code'"
    echo "  3. Note the pairing IP:port and 6-digit code"
    echo "  4. Run: $0 pair <pairing-ip:port> <code>"
    echo "  5. Then run: $0 <main-ip:port>"
    echo ""
    echo "Or for pairing:"
    echo "  $0 pair <ip:port> <code>"
    exit 1
fi

if ! command -v adb &> /dev/null; then
    echo "ERROR: adb not found. Install with: brew install android-platform-tools"
    exit 1
fi

if [[ "$1" == "pair" ]]; then
    if [[ -z "$2" || -z "$3" ]]; then
        echo "Usage: $0 pair <ip:port> <pairing-code>"
        exit 1
    fi
    echo "Pairing with $2..."
    if ! adb pair "$2" "$3"; then
        echo ""
        echo "Pairing failed. This is often an ADB glitch."
        echo "Attempting to restart ADB server..."
        adb kill-server
        adb start-server
        echo "Retrying pairing..."
        sleep 2
        adb pair "$2" "$3"
    fi
    echo ""
    echo "Paired! Now run: $0 <main-ip:port>"
    echo "(Get main IP:port from Wireless debugging screen, NOT the pairing dialog)"
    exit 0
fi

DEVICE_ADDR="$1"

echo "Connecting to $DEVICE_ADDR..."
adb connect "$DEVICE_ADDR"

echo ""
echo "Verifying connection..."
if adb devices | grep -q "$DEVICE_ADDR"; then
    echo "Connected successfully."
else
    echo "Connection failed. Make sure:"
    echo "  1. Device and computer are on same WiFi"
    echo "  2. Wireless debugging is enabled"
    echo "  3. You've paired this session (run: $0 pair <ip:port> <code>)"
    exit 1
fi

echo ""
echo "================================================"
echo "Device reconnected!"
echo "================================================"
echo ""
echo "Next: Open Shizuku app → Start via Wireless debugging → Pair"
echo ""
