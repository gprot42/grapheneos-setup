# GrapheneOS Setup Automation

Automated setup scripts and tools for GrapheneOS devices, including batch app installation and configuration.

## Overview

This repository provides:
- **Automated device setup** via wireless ADB
- **Batch app installation** from trusted sources
- **Aurora Store integration** for app updates
- **GrapheneOS-specific configurations**

## Aurora Store Feature Proposal

This repo includes a detailed feature proposal for [Aurora Store](https://gitlab.com/AuroraOSS/AuroraStore) to enable batch app deployment without requiring Shizuku or Device Owner mode.

See: [aurora-store-feature-proposal.md](aurora-store-feature-proposal.md)

## Quick Start

```bash
# Connect device via USB with debugging enabled
adb devices

# Run complete setup
./scripts/00-complete-setup.sh

# Or just batch install apps
./scripts/batch-install-apps.sh
```

## Directory Structure

```
├── scripts/
│   ├── 00-complete-setup.sh      # Main setup script
│   ├── batch-install-apps.sh     # Batch app installer
│   └── ...
├── config/
│   ├── settings.conf             # Configuration options
│   └── recommended-apps.txt      # App checklist
├── apks/
│   ├── fdroid.apk                # F-Droid
│   ├── aurora-store.apk          # Aurora Store
│   ├── shizuku.apk               # Shizuku
│   └── obtainium.apk             # Obtainium
└── aurora-store-feature-proposal.md
```

## Requirements

- macOS or Linux with ADB installed
- GrapheneOS device with USB debugging enabled
- USB cable or wireless ADB connection

## Related Projects

- **Aurora Store**: https://gitlab.com/AuroraOSS/AuroraStore - Google Play alternative
- **GrapheneOS**: https://grapheneos.org - Privacy-focused Android
- **Shizuku**: https://github.com/RikkaApps/Shizuku - ADB privileges for apps

## License

MIT
