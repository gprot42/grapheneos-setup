# GrapheneOS Configuration & Shizuku Setup Guide

## Official Resources

| Resource | URL |
|----------|-----|
| GrapheneOS Homepage | https://grapheneos.org |
| Web Installer | https://grapheneos.org/install/web |
| Supported Devices | https://grapheneos.org/faq#device-support |
| Usage Guide | https://grapheneos.org/usage |
| Releases / Downloads | https://grapheneos.org/releases |
| Shizuku | https://github.com/RikkaApps/Shizuku/releases |
| Aurora Store | https://aurorastore.org |
| F-Droid | https://f-droid.org |

---

## Quick Start

> **Note:** These scripts configure your device AFTER GrapheneOS is installed.
> To install GrapheneOS, see [Part 1](#part-1-grapheneos-installation-pixel-10) or visit https://grapheneos.org/install/web

### Recommended: Interactive Setup Wizard

```bash
# Install ADB first (macOS)
brew install android-platform-tools

# Run the complete setup wizard (guides you through everything)
./scripts/00-complete-setup.sh
```

The wizard will:
1. Show you exactly what settings will be applied
2. Show you what apps will be installed
3. Guide you through manual steps on device
4. Run all automated steps at the right time
5. Tell you what to do next

### After Reboot

```bash
./scripts/00-complete-setup.sh reboot
```

### View Configuration Without Running

```bash
./scripts/00-complete-setup.sh info
```

---

## Automation Overview

| Phase | Method | Script | Notes |
|-------|--------|--------|-------|
| **Complete Setup** | Interactive | `00-complete-setup.sh` | Guides through entire process |
| **Post-Reboot** | **Scripted** | `02-post-reboot.sh` | Quick reconnect after reboot |
| OS Installation | Semi-automated | Web installer | USB required, manual button presses |
| ADB Pairing | **Scripted** | `01-setup-grapheneos.sh pair` | One command |
| System Settings | **Scripted** | `01-setup-grapheneos.sh settings` | ADB commands |
| APK Downloads | **Scripted** | `01-setup-grapheneos.sh download` | F-Droid, Shizuku, Aurora, Obtainium |
| APK Installation | **Scripted** | `01-setup-grapheneos.sh install` | Via ADB |
| Shizuku Pairing | Manual | On-device | Required after each reboot |
| Aurora Config | Manual | On-device | One-time setup |
| App Installation | **Automated** | Aurora + Shizuku | Silent installs |

### What's Automated vs Manual

| Automated (via scripts) | Manual (on-device) |
|------------------------|-------------------|
| ADB pairing/connection | Shizuku wireless pairing (per-boot) |
| System settings (most) | Exploit protection timeouts |
| Private DNS config | Auto-reboot setting |
| APK downloads | Aurora → Shizuku config |
| APK installation | App-specific settings |
| Battery percentage | Screenshot EXIF setting |
| Screen timeout | SIM/LTE preference |

### Connection Requirements
- **USB cable:** OS installation only (Part 1)
- **Wireless:** Everything else (Parts 2-5)

---

## How the Components Work Together

### Component Roles

| Component | What It Does | What It Does NOT Do |
|-----------|--------------|---------------------|
| **Shizuku** | Provides ADB-level privileges to other apps | Does NOT download or install apps itself |
| **Aurora Store** | Downloads APKs from Google Play | Needs Shizuku for silent installs |
| **F-Droid** | Downloads open-source APKs | No Shizuku support (prompts for each install) |
| **Obtainium** | Downloads APKs from GitHub/GitLab | Can use Shizuku for silent installs |
| **Setup Scripts** | Downloads initial APKs via computer | Uses `adb install`, not Shizuku |

### Installation Flow

```
┌──────────────────────────────────────────────────────────────────────────┐
│ INITIAL SETUP (via computer)                                             │
│                                                                          │
│   Computer                         Device                                │
│   ────────                         ──────                                │
│   curl downloads APKs  ─────────►  adb install  ─────►  Apps installed   │
│   (F-Droid, Shizuku,               (via USB/wireless)                    │
│    Aurora, Obtainium)                                                    │
└──────────────────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────────────────┐
│ ONGOING APP INSTALLS (on device, after setup)                            │
│                                                                          │
│   Aurora Store                     Shizuku                               │
│   ────────────                     ───────                               │
│   1. User taps "Install"           3. Grants PackageManager access       │
│   2. Downloads APK from Play       4. Aurora installs silently           │
│       ─────────────────────────►      (no confirmation dialog)           │
│                                                                          │
│   WITHOUT Shizuku: User must tap "Install" confirmation for EVERY app    │
└──────────────────────────────────────────────────────────────────────────┘
```

### Why Each Component is Needed

| If You Skip... | Consequence |
|----------------|-------------|
| Shizuku | Every app install requires manual "Install" confirmation |
| Aurora Store | No access to Google Play apps (only F-Droid/GitHub) |
| F-Droid | No access to open-source apps with reproducible builds |
| Obtainium | No automatic updates from GitHub releases |

---

## Part 1: GrapheneOS Installation (Pixel 10)

> **CONNECTION: USB cable required for this section**

### Supported Pixel 10 Devices
| Device | Codename | Status |
|--------|----------|--------|
| Pixel 10 | frankel | Experimental |
| Pixel 10 Pro | blazer | Experimental |
| Pixel 10 Pro XL | mustang | Experimental |
| Pixel 10 Pro Fold | rango | Experimental |

### Prerequisites
- **Computer:** 2GB RAM, 32GB storage free
- **Browser:** Chrome, Edge, Brave, or Chromium (NOT incognito mode)
- **USB Cable:** High-quality USB-C (use the one from device box) - **REQUIRED**
- **OS:** macOS 14+, Windows 10/11, or supported Linux distro

---

### Step 1.1: Prepare Device on Stock Android
**Location:** On device (no cable yet)

1. Power on Pixel 10
2. Complete minimal stock Android setup (skip Google account)
3. Connect to WiFi
4. Go to `Settings → About phone`
5. Tap "Build number" 7 times → Developer Options unlocked
6. Go to `Settings → System → Developer options`
7. Enable "OEM unlocking" (requires internet)

---

### Step 1.2: Boot to Bootloader
**Location:** On device (no cable yet)

1. Power off device completely
2. Hold **Volume Down + Power** simultaneously
3. Keep holding until bootloader appears
4. Screen shows "Fastboot Mode" with red warning triangle
5. **DO NOT** press power to activate Start menu

---

### Step 1.3: Connect USB and Run Web Installer
**Location:** Computer + Device

> **PLUG IN USB CABLE NOW**

1. Open browser: **https://grapheneos.org/install/web**
2. Connect device to computer via USB-C cable
3. Click **"Unlock bootloader"**
   - On device: Use volume keys to select "Unlock" → Press power to confirm
4. Click **"Download release"** → Wait for download to complete
5. Click **"Flash release"** → Installer flashes all partitions automatically (2-5 min)
6. Click **"Lock bootloader"**
   - On device: Use volume keys to select "Lock" → Press power to confirm
7. Device reboots into GrapheneOS

> **USB CABLE NO LONGER REQUIRED AFTER THIS STEP**

---

### Step 1.4: Complete GrapheneOS Setup
**Location:** On device only

1. Select language and region
2. Connect to WiFi
3. Skip Google account (or add later for specific apps)
4. Set PIN/password (required)
5. Complete setup wizard
6. Enable Developer Options again:
   - `Settings → About phone → Tap "Build number" 7 times`

---

## Part 2: System Configuration via Wireless ADB

> **CONNECTION: Wireless only - no USB needed**

### Step 2.1: Enable Wireless Debugging
**Location:** On device

1. `Settings → System → Developer options`
2. Scroll to "Wireless debugging" → Toggle **ON**
3. Tap "Wireless debugging" to enter submenu
4. Note the **IP address and port** shown (e.g., `192.168.1.100:5555`)

---

### Step 2.2: Pair and Connect [SCRIPTED]
**Location:** On device + Computer (same WiFi network)

**On device:**
1. In Wireless debugging menu, tap **"Pair device with pairing code"**
2. Note the **pairing code** (6 digits) and **pairing port** (different from main port)

**On computer:**
```bash
# Pair with device
./scripts/01-setup-grapheneos.sh pair 192.168.1.100:37123 123456

# Connect to device (use main port, not pairing port)
./scripts/01-setup-grapheneos.sh connect 192.168.1.100:5555
```

Or manually:
```bash
adb pair 192.168.1.100:37123    # Enter pairing code when prompted
adb connect 192.168.1.100:5555
adb devices                      # Verify connection
```

---

### Step 2.3: Apply System Settings [SCRIPTED]
**Location:** Computer (connected via wireless ADB)

```bash
# Apply all automated settings
./scripts/01-setup-grapheneos.sh settings
```

This configures:
- Disable auto time sync (prevents NTP pings)
- Enable battery percentage
- Set Private DNS to AdGuard
- Set screen timeout to 2 minutes
- Disable auto-rotate
- Set animation scales to 0.5x

---

### Step 2.4: Manual Settings (Not Accessible via ADB)
**Location:** On device

These settings must be configured manually in the Settings app:

```
Settings → Network & Internet → SIMs → Preferred network type → LTE

Settings → Security & privacy → More security & privacy → Auto reboot → Disabled

Settings → Security & privacy → Privacy → Save screenshot timestamp to EXIF → ON

Settings → Security & privacy → Exploit protection:
  - Turn off Wi-Fi automatically → 30 minutes
  - Turn off Bluetooth automatically → 30 minutes
  - Turn off NFC automatically → 30 minutes
```

---

## Part 3: Shizuku Setup

> **CONNECTION: Wireless only - no USB needed**
> **REQUIRED: Repeat after each device reboot**

### What is Shizuku?

Shizuku is a **privilege provider**, not an app store. It:
- Provides ADB-level permissions to apps that request them
- Runs a background service that other apps connect to
- Does NOT download or install apps itself

### How Apps Use Shizuku

```
Aurora Store → "I need to install an APK silently"
     ↓
Shizuku → "Granted. Here's PackageManager access"
     ↓
Aurora Store → Installs APK without user prompt
```

### Why Shizuku?
- Default "Session Installer" in Aurora requires tapping "Install" for each app
- With Shizuku: Aurora downloads → automatic background install (no prompts)
- Works for single apps, batch installs, and auto-updates
- No permanent system changes — safe for security-focused setups

### Apps That Can Use Shizuku
| App | Shizuku Feature |
|-----|-----------------|
| Aurora Store | Silent app installation |
| Obtainium | Silent APK updates from GitHub |
| Swift Backup | Backup without root |
| Amarok | Hide apps without root |

---

### Step 3.1: Install Shizuku APK
**Location:** On device

Download and install from:
- **F-Droid (IzzyOnDroid repo):** Search "Shizuku" in F-Droid
- **GitHub:** https://github.com/RikkaApps/Shizuku/releases

---

### Step 3.2: Enable Wireless Debugging (if not already enabled)
**Location:** On device

1. `Settings → System → Developer options`
2. Toggle **Wireless debugging → ON**
3. Tap "Wireless debugging" to enter submenu
4. Tap **"Pair device with pairing code"**
5. Note the **6-digit pairing code** shown

---

### Step 3.3: Start Shizuku Service
**Location:** On device

1. Open **Shizuku** app
2. Tap **"Start via Wireless debugging"**
3. Tap **"Pair"**
4. Enter the 6-digit pairing code from Step 3.2
5. Wait for status to show **"Shizuku is running"** with "adb" indicator

---

### Step 3.4: Configure Battery Settings (One-time)
**Location:** On device

```
Settings → Apps → Shizuku → Battery → Unrestricted
```
This prevents Android from killing Shizuku in background.

---

### Post-Reboot Procedure (~30 seconds)
After every device reboot, Shizuku stops and must be restarted:

1. `Settings → Developer options → Wireless debugging` → Toggle **OFF** then **ON**
2. Open **Shizuku** app
3. Tap **"Start via Wireless debugging"** → **"Pair"**
4. Enter new pairing code
5. Verify status shows **"Shizuku is running"**

---

### Troubleshooting
| Issue | Solution |
|-------|----------|
| Pairing fails | Force-close Shizuku, toggle wireless debugging off/on, retry |
| Service stops randomly | Settings → Apps → Shizuku → Battery → Unrestricted |
| Aurora doesn't see Shizuku | Restart both apps, ensure Shizuku shows "running" |

---

## Part 4: Aurora Store Setup

> **CONNECTION: Wireless only - no USB needed**

---

### Step 4.1: Install Aurora Store
**Location:** On device

Download and install from:
- **F-Droid:** Search "Aurora Store"
- **Direct:** https://aurorastore.org

---

### Step 4.2: Configure Shizuku Installation Method
**Location:** On device

1. Open **Aurora Store**
2. Go to `Settings → Installation`
3. Tap **"Installation method"**
4. Select **"Shizuku"**
5. Grant permission when Shizuku prompts

---

### Step 4.3: Enable Auto-Updates
**Location:** On device

```
Aurora Store → Settings → Updates:
  - Check for updates automatically → ON
  - Install updates automatically → ON
```

---

### Result
- Tap any app → "Install" → Downloads and installs silently in background
- Updates happen automatically without prompts
- Batch installs work seamlessly

---

## Part 5: App Installation List

### Installation Strategy

**Recommended order:**
1. **F-Droid first** - Install F-Droid APK manually from f-droid.org
2. **Essential F-Droid apps** - Install Shizuku, Aurora Store, Obtainium via F-Droid
3. **Configure Shizuku** - Pair via wireless debugging
4. **Aurora Store** - Set Shizuku as install method, then install remaining apps silently

**Why prefer F-Droid?**
- Open source, auditable builds
- No Google Play dependencies
- Privacy-respecting update checks
- Use F-Droid when available; Aurora Store for proprietary apps only

### Source Key
| Symbol | Meaning | Install Via |
|--------|---------|-------------|
| **[F]** | F-Droid | Prefer this source when available |
| **[A]** | Aurora Store only | Use for proprietary/Play Store apps |
| **[G]** | GitHub/Direct APK | Use Obtainium for auto-updates |
| **[M]** | Manual config required | App needs post-install setup |

### Essential Apps (Install First)
| App | Source | Notes |
|-----|--------|-------|
| F-Droid | [G] f-droid.org | Install first, primary FOSS app source |
| Aurora Store | [F] | Use Shizuku for silent installs |
| Obtainium | [F][G] | Direct APK updates from GitHub |
| Shizuku | [G] | ADB privileges for silent installs |
| Shelter / Insular | [F] | Work profile isolation |

### Communication
| App | Source | Config |
|-----|--------|--------|
| Signal | [A][F] | Primary secure messenger |
| Session | [F][G] | Decentralized, no phone number required |
| Telegram X | [A] | |
| WhatsApp | [A] | [M] Settings → App → WhatsApp → Scope → Disabled |
| Discord | [A] | |

### Email
| App | Source | Config |
|-----|--------|--------|
| EdisonMail | [A] | [M] See config below |

**EdisonMail Configuration [MANUAL]:**
```
Settings → Focused inbox → OFF
Settings → Short Swipe Left → Disabled
Edit List → Add: Spam, Trash, DeFi, Full-Disclosure, Twitter, Wealth Mastery
Edit List → Disable: Subscriptions, Travel, Packages, Bills/Receipts, Entertainment, Deals
```

### Media
| App | Source | Config |
|-----|--------|--------|
| VLC | [A][F] | [M] Settings → Audio → Audio playlist mode → ON |
| Neutron Player | [A] | [M] Login via NeutronID (neutroncode.com/faq/54) |
| NewPipe | [F] | v0.27.2+ |
| Float Tube | [A] | |
| Plexamp | [A] | |
| Roon | [A] | |
| AntennaPod | [F] | Podcasts |
| Audiobookshelf | [F][G] | |
| Wavelet | [A] | [M] pittvandewitt.github.io/Wavelet/Settings |

### Productivity
| App | Source | Config |
|-----|--------|--------|
| Joplin | [F][G] | Notes, E2E sync |
| KeePassDX | [F] | Password manager |
| FreeOTP | [F] | 2FA (by RedHat) |
| DavX⁵ | [F] | CalDAV/CardDAV sync |
| Deepl | [A] | Translation |
| Microsoft Translator | [A] | |
| GptAssist | [A] | ChatGPT alternative |
| Voice Recorder | [A] | |

### Keyboards
| App | Source |
|-----|--------|
| Gboard | [A] |
| Microsoft Swiftkey | [A] |

### Finance
| App | Source | Notes |
|-----|--------|-------|
| Aqua Wallet | [G] | Bitcoin → prepaid VISA (via Dolphin Wallet) |
| CoinGecko | [A] | |
| DBS Digibank | [A] | Digital token limited to 1 device |
| UBS Twint | [A] | |
| Cards - Mobile Wallet | [A] | Google Pay alternative |

### Travel
| App | Source | Notes |
|-----|--------|-------|
| SBB Mobile | [A] | Swiss rail |
| Trenitalia | [A] | Italian rail |
| Ticketcorner | [A] | |
| Uber | [A] | |
| SingaporeAir | [A] | |
| osmAND | [F] | Offline maps |
| Alitalia | [A] | **Does not work on GrapheneOS** |

### Utilities
| App | Source |
|-----|--------|
| Brave | [A][F] |
| ExpressVPN | [A] |
| Simple Contacts | [F] |
| Synology Photos | [A] |
| Pixel Camera | [A] |
| BusyBox Free | [F] |
| Airdroid | [A] |
| Airolo | [A] |
| Breakthrough | [A] |
| Rootseed | [A] |

---

## Part 6: DNS Configuration

Use Private DNS instead of cellular DNS for privacy and ad-blocking.

### Recommended DNS Providers
| Provider | Address | Features |
|----------|---------|----------|
| AdGuard DNS | `dns.adguard-dns.com` | Ad/tracker blocking |
| Quad9 | `dns.quad9.net` | Security-focused, malware blocking |
| Cloudflare | `cloudflare-dns.com` | Fast, privacy-focused |

### Configuration
```
Settings → Network & Internet → Private DNS → Private DNS provider hostname
Enter: dns.adguard-dns.com
```

---

## Quick Reference: Post-Reboot Checklist

After each device reboot, perform these steps to restore full functionality:

### On Computer (Scripted)
```bash
# Pair (get new code from device each time)
./scripts/02-post-reboot.sh pair 192.168.1.100:37123 123456

# Connect
./scripts/02-post-reboot.sh 192.168.1.100:5555
```

### On Device (Manual)
```
[ ] Settings → Developer options → Wireless debugging → Toggle ON
[ ] Tap "Pair device with pairing code" → Note code
[ ] Open Shizuku → Start via Wireless debugging → Pair
[ ] Verify Shizuku shows "running" status
```

Time required: ~30 seconds once familiar.

---

## Script Reference

### Main Wrapper (Recommended)

| Command | Purpose |
|---------|---------|
| `./scripts/00-complete-setup.sh` | Interactive setup wizard (menu-driven) |
| `./scripts/00-complete-setup.sh reboot` | Reconnect after device reboot |
| `./scripts/00-complete-setup.sh info` | Show all settings/apps without running |
| `./scripts/00-complete-setup.sh settings` | Apply settings only (if already connected) |
| `./scripts/00-complete-setup.sh apps` | Download & install APKs only |

### Individual Scripts (Advanced)

| Command | Purpose |
|---------|---------|
| `./scripts/01-setup-grapheneos.sh pair <ip:port> <code>` | Pair with device |
| `./scripts/01-setup-grapheneos.sh connect <ip:port>` | Connect to paired device |
| `./scripts/01-setup-grapheneos.sh settings` | Apply system settings via ADB |
| `./scripts/01-setup-grapheneos.sh download` | Download essential APKs |
| `./scripts/01-setup-grapheneos.sh install` | Install APKs via ADB |
| `./scripts/01-setup-grapheneos.sh all <ip:port>` | Run settings + download + install |
| `./scripts/01-setup-grapheneos.sh status` | Check ADB connection |
| `./scripts/02-post-reboot.sh pair <ip:port> <code>` | Pair after reboot |
| `./scripts/02-post-reboot.sh <ip:port>` | Reconnect after reboot |
