# Aurora Store Feature Proposal: Batch App Deployment Without Shizuku

**Repository:** https://gitlab.com/AuroraOSS/AuroraStore  
**Proposal Date:** January 2026  
**Target Version:** Aurora Store 5.x  

---

## Executive Summary

This proposal outlines a set of features to enable **batch app deployment during new phone setup** without requiring Shizuku, root access, or Device Owner mode. The goal is to reduce friction for users migrating to a new device or restoring a known app configuration.

---

## Problem Statement

### Current Pain Points

1. **Shizuku Dependency**: Silent installs require Shizuku, which needs:
   - Additional APK installation
   - Wireless debugging pairing (lost on every reboot)
   - User familiarity with ADB concepts

2. **Device Owner Limitations**: The existing Device Owner mode requires:
   - Removing ALL accounts before setup (impractical)
   - ADB command execution
   - Cannot be enabled after initial device setup with accounts

3. **No Batch Import Workflow**: While Aurora Store 4.6.0 added favorites import/export, there's no streamlined way to:
   - Import a list and immediately queue all apps for installation
   - Share app configurations via QR code or URL
   - Trigger installations from external tools (computer scripts, other apps)

4. **Session Installer UX**: Default installer requires user tap per app, making 20+ app installations tedious.

---

## Feature Specifications

---

## Feature 1: Batch Install Queue

### Overview
Add a queue-based installation system that manages sequential app downloads and installations, with intelligent prefetching to minimize wait time between installs.

### User Stories
- As a user, I want to select multiple apps and install them in sequence without returning to search each time
- As a user, I want to see my progress through a batch install (e.g., "5 of 23")
- As a user, I want the next app ready to install immediately after I approve the current one

### Functional Requirements

| ID | Requirement | Priority |
|----|-------------|----------|
| F1.1 | "Install All" button on favorites/wishlist screen | P0 |
| F1.2 | Queue data structure supporting add, remove, reorder, pause, resume | P0 |
| F1.3 | Background download of next 2 apps while current install is pending | P0 |
| F1.4 | Progress indicator showing current position and total count | P0 |
| F1.5 | Skip button to bypass current app and proceed to next | P1 |
| F1.6 | Pause/Resume queue functionality | P1 |
| F1.7 | Persistent queue state surviving app restart | P1 |
| F1.8 | Notification showing queue progress when app is backgrounded | P2 |

### Technical Design

```kotlin
// Core queue manager
interface BatchInstallQueue {
    val state: StateFlow<QueueState>
    
    fun enqueue(apps: List<App>)
    fun enqueue(app: App)
    fun skip()
    fun pause()
    fun resume()
    fun cancel()
    fun remove(packageName: String)
    fun reorder(fromIndex: Int, toIndex: Int)
}

data class QueueState(
    val status: QueueStatus,          // IDLE, DOWNLOADING, AWAITING_INSTALL, INSTALLING, PAUSED
    val queue: List<QueuedApp>,
    val currentIndex: Int,
    val downloadProgress: Map<String, Float>,  // packageName -> 0.0-1.0
    val completedCount: Int,
    val failedCount: Int,
    val estimatedTimeRemaining: Duration?
)

data class QueuedApp(
    val app: App,
    val status: AppQueueStatus,       // PENDING, DOWNLOADING, DOWNLOADED, INSTALLING, INSTALLED, FAILED, SKIPPED
    val error: String?
)

enum class QueueStatus { IDLE, ACTIVE, PAUSED, COMPLETED }
```

### State Machine

```
                    ┌─────────────┐
                    │    IDLE     │
                    └──────┬──────┘
                           │ enqueue()
                           ▼
                    ┌─────────────┐
              ┌─────│ DOWNLOADING │◄────────┐
              │     └──────┬──────┘         │
              │            │ download       │
     pause()  │            │ complete       │ resume()
              │            ▼                │
              │     ┌─────────────┐         │
              │     │  AWAITING   │         │
              │     │   INSTALL   │         │
              │     └──────┬──────┘         │
              │            │ install        │
              │            │ callback       │
              │            ▼                │
              │     ┌─────────────┐         │
              └────►│   PAUSED    │─────────┘
                    └─────────────┘
                           │ queue empty
                           ▼
                    ┌─────────────┐
                    │  COMPLETED  │
                    └─────────────┘
```

### Download Prefetch Strategy

```kotlin
class PrefetchStrategy {
    companion object {
        const val PREFETCH_COUNT = 2          // Download 2 apps ahead
        const val MAX_PREFETCH_SIZE_MB = 200  // Don't prefetch if total > 200MB
        const val WIFI_ONLY_THRESHOLD_MB = 50 // Apps > 50MB only on WiFi
    }
    
    fun getAppsToDownload(queue: List<QueuedApp>, currentIndex: Int): List<App> {
        val candidates = queue
            .drop(currentIndex)
            .take(PREFETCH_COUNT + 1)
            .filter { it.status == AppQueueStatus.PENDING }
        
        // Respect data limits
        var totalSize = 0L
        return candidates.takeWhile { app ->
            totalSize += app.size
            totalSize <= MAX_PREFETCH_SIZE_MB * 1024 * 1024
        }
    }
}
```

### UI Components

```
┌─────────────────────────────────────────────────────────┐
│  ← Batch Install                              ⋮ Menu    │
├─────────────────────────────────────────────────────────┤
│                                                         │
│   ████████████████████░░░░░░░░░░  5 of 23               │
│                                                         │
│  ┌─────────────────────────────────────────────────┐    │
│  │  [Icon]  Signal Messenger                       │    │
│  │          ████████████░░░░  Installing...        │    │
│  │          45.2 MB                                │    │
│  └─────────────────────────────────────────────────┘    │
│                                                         │
│  NEXT UP                                                │
│  ┌─────────────────────────────────────────────────┐    │
│  │  [Icon]  Firefox        ✓ Ready                 │    │
│  ├─────────────────────────────────────────────────┤    │
│  │  [Icon]  Brave          ████░░ 67%              │    │
│  ├─────────────────────────────────────────────────┤    │
│  │  [Icon]  VLC            Queued                  │    │
│  └─────────────────────────────────────────────────┘    │
│                                                         │
│  ───────────────────────────────────────────────────    │
│  Estimated time: ~12 minutes                            │
│  Completed: 4  •  Failed: 0  •  Skipped: 1              │
│                                                         │
│  ┌──────────┐  ┌──────────────┐  ┌──────────────┐       │
│  │   Skip   │  │ Pause Queue  │  │  Cancel All  │       │
│  └──────────┘  └──────────────┘  └──────────────┘       │
└─────────────────────────────────────────────────────────┘
```

### Install Callback Handling

```kotlin
class InstallResultReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val packageName = intent.getStringExtra(PackageInstaller.EXTRA_PACKAGE_NAME)
        val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, -1)
        
        when (status) {
            PackageInstaller.STATUS_SUCCESS -> {
                batchQueue.onInstallSuccess(packageName)
                // Automatically show next install prompt
                batchQueue.promptNextInstall()
            }
            PackageInstaller.STATUS_FAILURE,
            PackageInstaller.STATUS_FAILURE_ABORTED -> {
                batchQueue.onInstallFailed(packageName, getErrorMessage(status))
                // Ask user: Retry / Skip / Cancel Queue
            }
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                // User needs to confirm - this is expected for Session Installer
                val confirmIntent = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
                context.startActivity(confirmIntent)
            }
        }
    }
}
```

### Acceptance Criteria
- [ ] User can select 20+ apps and tap "Install All"
- [ ] Next app is ready (downloaded) when user finishes approving current app
- [ ] Progress persists if user switches apps or receives a call
- [ ] Failed installs don't stop the queue; user can retry later
- [ ] Queue can be paused and resumed

---

## Feature 2: Intent/Deep Link API

### Overview
Expose a URI scheme (`aurora://`) that allows external applications, ADB commands, or web links to trigger app installations in Aurora Store.

### User Stories
- As a power user, I want to queue apps from my computer via ADB during initial setup
- As a developer, I want to create setup scripts that install apps via Aurora Store
- As a user, I want to click a link that opens Aurora Store with specific apps ready to install

### URI Scheme Specification

#### Base Scheme
```
aurora://install
```

#### Parameters

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `packages` | String | No* | Comma-separated package names |
| `list_url` | URL | No* | HTTPS URL to JSON app list |
| `name` | String | No | Display name for the import |
| `auto_start` | Boolean | No | Start install immediately (default: false) |

*One of `packages` or `list_url` is required

#### Examples

```bash
# Single app
aurora://install?packages=com.signal.android

# Multiple apps
aurora://install?packages=com.signal.android,org.mozilla.firefox,com.brave.browser

# Named list
aurora://install?packages=com.signal.android,org.mozilla.firefox&name=Privacy%20Apps

# Remote list
aurora://install?list_url=https://example.com/my-apps.json

# Auto-start installation
aurora://install?packages=com.signal.android&auto_start=true
```

### JSON List Format

```json
{
  "schema_version": 1,
  "name": "My Privacy Setup",
  "description": "Essential apps for a privacy-focused phone",
  "created": "2026-01-11T10:00:00Z",
  "apps": [
    {
      "package": "com.signal.android",
      "name": "Signal",
      "required": true,
      "notes": "Primary messenger"
    },
    {
      "package": "org.mozilla.firefox",
      "name": "Firefox",
      "required": false
    },
    {
      "package": "com.brave.browser",
      "name": "Brave Browser",
      "required": false,
      "alternative_to": "org.mozilla.firefox"
    }
  ]
}
```

### ADB Integration

```bash
# From computer during device setup

# Queue single app
adb shell am start -a android.intent.action.VIEW \
    -d "aurora://install?packages=com.signal.android"

# Queue multiple apps
adb shell am start -a android.intent.action.VIEW \
    -d "aurora://install?packages=com.signal.android,org.mozilla.firefox,com.brave.browser"

# Queue from hosted list
adb shell am start -a android.intent.action.VIEW \
    -d "aurora://install?list_url=https://example.com/apps.json"

# Push local JSON and import
adb push my-apps.json /sdcard/Download/
adb shell am start -a android.intent.action.VIEW \
    -d "aurora://install?list_url=file:///sdcard/Download/my-apps.json"
```

### Android Manifest Configuration

```xml
<activity
    android:name=".ui.intent.IntentHandlerActivity"
    android:exported="true"
    android:theme="@style/Theme.Transparent">
    
    <intent-filter>
        <action android:name="android.intent.action.VIEW" />
        <category android:name="android.intent.category.DEFAULT" />
        <category android:name="android.intent.category.BROWSABLE" />
        <data android:scheme="aurora" />
    </intent-filter>
    
    <!-- Also support HTTPS links to aurora domains -->
    <intent-filter android:autoVerify="true">
        <action android:name="android.intent.action.VIEW" />
        <category android:name="android.intent.category.DEFAULT" />
        <category android:name="android.intent.category.BROWSABLE" />
        <data android:scheme="https" 
              android:host="auroraoss.com"
              android:pathPrefix="/install" />
    </intent-filter>
</activity>
```

### Intent Handler Implementation

```kotlin
class IntentHandlerActivity : ComponentActivity() {
    
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        
        val uri = intent.data ?: run {
            showError("Invalid intent")
            return
        }
        
        when (uri.host) {
            "install" -> handleInstallIntent(uri)
            else -> showError("Unknown action: ${uri.host}")
        }
    }
    
    private fun handleInstallIntent(uri: Uri) {
        val packages = uri.getQueryParameter("packages")
        val listUrl = uri.getQueryParameter("list_url")
        val name = uri.getQueryParameter("name") ?: "Imported Apps"
        val autoStart = uri.getBooleanQueryParameter("auto_start", false)
        
        when {
            packages != null -> {
                val packageList = packages.split(",").map { it.trim() }
                showConfirmationDialog(packageList, name, autoStart)
            }
            listUrl != null -> {
                fetchRemoteList(listUrl, name, autoStart)
            }
            else -> showError("Missing packages or list_url parameter")
        }
    }
    
    private fun showConfirmationDialog(
        packages: List<String>,
        name: String,
        autoStart: Boolean
    ) {
        // SECURITY: Always show confirmation before processing external intents
        setContent {
            ImportConfirmationDialog(
                title = "Import App List",
                message = "Add ${packages.size} apps from \"$name\" to install queue?",
                packages = packages,
                onConfirm = {
                    viewModel.queueApps(packages, autoStart)
                    navigateToQueue()
                },
                onCancel = { finish() }
            )
        }
    }
}
```

### Security Requirements

| ID | Requirement | Implementation |
|----|-------------|----------------|
| S2.1 | Always prompt user before processing external intents | Confirmation dialog required |
| S2.2 | Show full list of apps before queuing | Expandable list in dialog |
| S2.3 | Only accept HTTPS URLs for remote lists | Validate URL scheme |
| S2.4 | Rate limit intent processing | Max 1 intent per 5 seconds |
| S2.5 | Validate JSON schema before processing | Schema validation |
| S2.6 | Limit list size | Max 100 apps per import |

### Acceptance Criteria
- [ ] `aurora://install?packages=...` opens Aurora Store with confirmation dialog
- [ ] ADB command successfully queues apps
- [ ] Remote JSON lists are fetched and validated
- [ ] User MUST confirm before any apps are queued
- [ ] Invalid/malformed intents show helpful error messages

---

## Feature 3: QR Code App List Sharing

### Overview
Enable users to generate and scan QR codes containing app lists for easy sharing between devices or from printed/digital setup guides.

### User Stories
- As a user, I want to scan a QR code to import a recommended app list
- As a user, I want to share my app list with a friend via QR code
- As a guide author, I want to include a QR code that readers can scan to install apps

### QR Code Content Formats

#### Direct Package List (Small Lists, ≤10 apps)
```
aurora://install?packages=com.signal.android,org.mozilla.firefox&name=Privacy
```

#### URL Reference (Large Lists, >10 apps)
```
aurora://install?list_url=https://example.com/lists/abc123.json
```

#### Compressed Package List (Medium Lists, 10-30 apps)
```
aurora://install?b64=eyJuYW1lIjoiUHJpdmFjeSIsImFwcHMiOlsiY29tLnNpZ25hbC5hbmRyb2lkIl19
```
(Base64-encoded, gzip-compressed JSON)

### QR Code Scanner UI

```
┌─────────────────────────────────────────────────────────┐
│  ← Scan App List                                        │
├─────────────────────────────────────────────────────────┤
│                                                         │
│   ┌─────────────────────────────────────────────────┐   │
│   │                                                 │   │
│   │                                                 │   │
│   │              [ Camera Viewfinder ]              │   │
│   │                                                 │   │
│   │                                                 │   │
│   │        ┌───────────────────────┐                │   │
│   │        │                       │                │   │
│   │        │   [ QR Frame Guide ]  │                │   │
│   │        │                       │                │   │
│   │        └───────────────────────┘                │   │
│   │                                                 │   │
│   └─────────────────────────────────────────────────┘   │
│                                                         │
│   Point camera at a QR code containing an Aurora        │
│   app list. The list will be imported automatically.    │
│                                                         │
│   ┌─────────────────────────────────────────────────┐   │
│   │  Tip: You can also import from Gallery          │   │
│   └─────────────────────────────────────────────────┘   │
│                                                         │
│             [ Import from Gallery ]                     │
│                                                         │
└─────────────────────────────────────────────────────────┘
```

### QR Code Generator UI

```
┌─────────────────────────────────────────────────────────┐
│  ← Share App List                                       │
├─────────────────────────────────────────────────────────┤
│                                                         │
│   Share "My Favorites" (12 apps)                        │
│                                                         │
│   ┌─────────────────────────────────────────────────┐   │
│   │                                                 │   │
│   │           ████████████████████████              │   │
│   │           ██                    ██              │   │
│   │           ██   ██████  ██████   ██              │   │
│   │           ██   ██  ██  ██  ██   ██              │   │
│   │           ██   ██████  ██████   ██              │   │
│   │           ██                    ██              │   │
│   │           ████████████████████████              │   │
│   │                                                 │   │
│   └─────────────────────────────────────────────────┘   │
│                                                         │
│   Scan this QR code with Aurora Store on another        │
│   device to import this app list.                       │
│                                                         │
│   ┌──────────────┐  ┌──────────────┐                   │
│   │  Save Image  │  │    Share     │                   │
│   └──────────────┘  └──────────────┘                   │
│                                                         │
│   ─────────────────────────────────────────────────────  │
│                                                         │
│   APPS IN THIS LIST                                     │
│   • Signal Messenger                                    │
│   • Firefox                                             │
│   • Brave Browser                                       │
│   • ... and 9 more                                      │
│                                                         │
└─────────────────────────────────────────────────────────┘
```

### Implementation

```kotlin
// QR Scanner using ML Kit or ZXing
class QrScannerViewModel : ViewModel() {
    
    private val barcodeScanner = BarcodeScanning.getClient(
        BarcodeScannerOptions.Builder()
            .setBarcodeFormats(Barcode.FORMAT_QR_CODE)
            .build()
    )
    
    fun processImage(imageProxy: ImageProxy) {
        val inputImage = InputImage.fromMediaImage(
            imageProxy.image!!,
            imageProxy.imageInfo.rotationDegrees
        )
        
        barcodeScanner.process(inputImage)
            .addOnSuccessListener { barcodes ->
                barcodes.firstOrNull()?.rawValue?.let { content ->
                    if (content.startsWith("aurora://")) {
                        handleAuroraUri(Uri.parse(content))
                    }
                }
            }
    }
}

// QR Generator
class QrGeneratorViewModel : ViewModel() {
    
    fun generateQrCode(apps: List<App>, name: String): Bitmap {
        val content = when {
            apps.size <= 10 -> {
                // Direct package list
                val packages = apps.joinToString(",") { it.packageName }
                "aurora://install?packages=$packages&name=${name.urlEncode()}"
            }
            apps.size <= 30 -> {
                // Compressed JSON
                val json = Json.encodeToString(AppListDto(name, apps.map { it.packageName }))
                val compressed = gzip(json)
                val encoded = Base64.encodeToString(compressed, Base64.URL_SAFE)
                "aurora://install?b64=$encoded"
            }
            else -> {
                // Too large for QR - suggest alternative
                throw TooManyAppsException("List too large for QR code. Use file sharing instead.")
            }
        }
        
        return QRCodeWriter().encode(
            content,
            BarcodeFormat.QR_CODE,
            512, 512
        ).toBitmap()
    }
}
```

### Navigation Integration

```kotlin
// Add to main navigation
sealed class Screen {
    object QrScanner : Screen()
    object QrGenerator : Screen()
}

// Menu item in Favorites screen
@Composable
fun FavoritesScreen() {
    Scaffold(
        topBar = {
            TopAppBar(
                actions = {
                    IconButton(onClick = { navController.navigate(Screen.QrScanner) }) {
                        Icon(Icons.Default.QrCodeScanner, "Scan QR")
                    }
                    IconButton(onClick = { navController.navigate(Screen.QrGenerator) }) {
                        Icon(Icons.Default.QrCode, "Share as QR")
                    }
                }
            )
        }
    ) { /* ... */ }
}
```

### Acceptance Criteria
- [ ] User can scan QR code containing aurora:// URI
- [ ] User can generate QR code from favorites list
- [ ] QR codes work for lists up to 30 apps
- [ ] Large lists show error with alternative suggestion
- [ ] QR can be saved to gallery or shared

---

## Feature 4: Setup Mode UI

### Overview
A dedicated, distraction-free interface optimized for batch installing apps during initial device setup, with progress tracking and time estimation.

### User Stories
- As a new phone user, I want a focused interface while installing 20+ apps
- As a user, I want to know how long the installation will take
- As a user, I want to do something else while waiting (listen to music, etc.)

### UI Design

#### Main Setup Mode Screen

```
┌─────────────────────────────────────────────────────────┐
│                                                         │
│              📱 SETUP MODE                              │
│                                                         │
│   Installing your apps...                               │
│                                                         │
│        ████████████████████████░░░░░░░░░░               │
│                                                         │
│              12 of 28 apps installed                    │
│                                                         │
├─────────────────────────────────────────────────────────┤
│                                                         │
│   ┌─────────────────────────────────────────────────┐   │
│   │                                                 │   │
│   │     [Large App Icon]                            │   │
│   │                                                 │   │
│   │         VLC Media Player                        │   │
│   │         32.5 MB • Video player                  │   │
│   │                                                 │   │
│   │      Tap the system Install button when         │   │
│   │      the prompt appears                         │   │
│   │                                                 │   │
│   │             ⏳ Waiting for install...           │   │
│   │                                                 │   │
│   └─────────────────────────────────────────────────┘   │
│                                                         │
├─────────────────────────────────────────────────────────┤
│   COMING UP NEXT                                        │
│   ┌────────────────────────────────────────────────┐    │
│   │ [Icon] Firefox           ✓ Ready to install    │    │
│   │ [Icon] Brave             ████░░░░ 62%          │    │
│   │ [Icon] Signal            Queued                │    │
│   └────────────────────────────────────────────────┘    │
│                                                         │
├─────────────────────────────────────────────────────────┤
│                                                         │
│   ⏱️  ~15 minutes remaining                             │
│                                                         │
│   ┌────────┐  ┌────────────┐  ┌─────────────────┐       │
│   │  Skip  │  │   Pause    │  │  Exit Setup     │       │
│   └────────┘  └────────────┘  └─────────────────┘       │
│                                                         │
└─────────────────────────────────────────────────────────┘
```

#### Completion Screen

```
┌─────────────────────────────────────────────────────────┐
│                                                         │
│                        🎉                               │
│                                                         │
│              Setup Complete!                            │
│                                                         │
│        ████████████████████████████████████             │
│                                                         │
│           25 apps installed successfully                │
│                                                         │
├─────────────────────────────────────────────────────────┤
│                                                         │
│   SUMMARY                                               │
│   ─────────────────────────────────────────────────     │
│   ✓ Installed:     25                                   │
│   ⏭️ Skipped:       2                                   │
│   ✗ Failed:         1   [View Details]                  │
│   ─────────────────────────────────────────────────     │
│   Total time:      18 minutes                           │
│                                                         │
├─────────────────────────────────────────────────────────┤
│                                                         │
│   FAILED APPS                                           │
│   ┌────────────────────────────────────────────────┐    │
│   │ [Icon] Some App    Error: Version conflict     │    │
│   │                    [Retry]  [Dismiss]          │    │
│   └────────────────────────────────────────────────┘    │
│                                                         │
├─────────────────────────────────────────────────────────┤
│                                                         │
│              [ Done - Exit Setup Mode ]                 │
│                                                         │
└─────────────────────────────────────────────────────────┘
```

### Time Estimation Algorithm

```kotlin
class TimeEstimator {
    
    private val downloadSpeedSamples = mutableListOf<Float>() // bytes/second
    private val installTimeSamples = mutableListOf<Long>()    // milliseconds
    
    fun estimateRemainingTime(
        remainingApps: List<QueuedApp>,
        currentDownloadSpeed: Float?
    ): Duration {
        // Average download speed from recent samples
        val avgDownloadSpeed = if (downloadSpeedSamples.isNotEmpty()) {
            downloadSpeedSamples.takeLast(5).average().toFloat()
        } else {
            currentDownloadSpeed ?: 1_000_000f // Default 1 MB/s
        }
        
        // Average install time (user tap + system install)
        val avgInstallTime = if (installTimeSamples.isNotEmpty()) {
            installTimeSamples.takeLast(5).average().toLong()
        } else {
            15_000L // Default 15 seconds per app
        }
        
        // Calculate remaining download time
        val remainingBytes = remainingApps
            .filter { it.status == AppQueueStatus.PENDING || it.status == AppQueueStatus.DOWNLOADING }
            .sumOf { it.app.size }
        val downloadTime = (remainingBytes / avgDownloadSpeed * 1000).toLong()
        
        // Calculate remaining install time
        val remainingInstalls = remainingApps.count { 
            it.status != AppQueueStatus.INSTALLED && it.status != AppQueueStatus.SKIPPED 
        }
        val installTime = remainingInstalls * avgInstallTime
        
        // Download happens in parallel with installs, so take the max
        return max(downloadTime, installTime).milliseconds
    }
    
    fun recordDownloadSpeed(bytesPerSecond: Float) {
        downloadSpeedSamples.add(bytesPerSecond)
        if (downloadSpeedSamples.size > 20) downloadSpeedSamples.removeFirst()
    }
    
    fun recordInstallTime(milliseconds: Long) {
        installTimeSamples.add(milliseconds)
        if (installTimeSamples.size > 20) installTimeSamples.removeFirst()
    }
}
```

### Background Audio Support

```kotlin
// Ensure install prompts don't pause user's music
class SetupModeActivity : ComponentActivity() {
    
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        
        // Request audio focus that allows ducking (music continues at lower volume)
        val audioManager = getSystemService(AudioManager::class.java)
        val focusRequest = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            .build()
        audioManager.requestAudioFocus(focusRequest)
    }
}
```

### Keep Screen On During Setup

```kotlin
@Composable
fun SetupModeScreen() {
    // Keep screen on during batch install
    val view = LocalView.current
    DisposableEffect(Unit) {
        view.keepScreenOn = true
        onDispose { view.keepScreenOn = false }
    }
    
    // ... rest of UI
}
```

### Acceptance Criteria
- [ ] Setup Mode provides distraction-free install experience
- [ ] Time estimation is reasonably accurate (±30%)
- [ ] User can listen to music while installing apps
- [ ] Screen stays on during setup
- [ ] Completion summary shows all results
- [ ] Failed apps can be retried from summary screen

---

## Feature 5: Local Setup Profiles

### Overview
Allow users to create, save, and share app list profiles locally without requiring server infrastructure. Profiles are stored as JSON files that can be imported/exported.

### User Stories
- As a user, I want to save my app list as a "profile" I can reuse
- As a user, I want to share my profile with friends via file sharing
- As a user, I want to import a profile from a file or URL

### Profile Format

```json
{
  "schema_version": 1,
  "profile": {
    "id": "550e8400-e29b-41d4-a716-446655440000",
    "name": "Privacy Essentials",
    "description": "My recommended apps for a privacy-focused setup",
    "author": "Anonymous",
    "created": "2026-01-11T10:00:00Z",
    "updated": "2026-01-11T10:00:00Z"
  },
  "apps": [
    {
      "package": "com.signal.android",
      "name": "Signal",
      "category": "communication",
      "required": true,
      "notes": "Primary secure messenger"
    },
    {
      "package": "org.mozilla.firefox",
      "name": "Firefox",
      "category": "browser",
      "required": false,
      "notes": null
    },
    {
      "package": "com.brave.browser",
      "name": "Brave",
      "category": "browser",
      "required": false,
      "alternative_to": "org.mozilla.firefox",
      "notes": "Choose this OR Firefox"
    }
  ],
  "categories": [
    {"id": "communication", "name": "Communication", "order": 1},
    {"id": "browser", "name": "Web Browsers", "order": 2}
  ]
}
```

### Profile Manager UI

```
┌─────────────────────────────────────────────────────────┐
│  ← Setup Profiles                             + Create   │
├─────────────────────────────────────────────────────────┤
│                                                         │
│  MY PROFILES                                            │
│  ┌─────────────────────────────────────────────────┐   │
│  │  📋 Privacy Essentials                          │   │
│  │     12 apps • Updated Jan 11, 2026              │   │
│  │     [Install All]  [Edit]  [Share]  [⋮]         │   │
│  ├─────────────────────────────────────────────────┤   │
│  │  📋 Work Setup                                  │   │
│  │     8 apps • Updated Jan 5, 2026                │   │
│  │     [Install All]  [Edit]  [Share]  [⋮]         │   │
│  └─────────────────────────────────────────────────┘   │
│                                                         │
│  ─────────────────────────────────────────────────────  │
│                                                         │
│  IMPORT PROFILE                                         │
│  ┌─────────────────────────────────────────────────┐   │
│  │  📂 Import from File                            │   │
│  ├─────────────────────────────────────────────────┤   │
│  │  🔗 Import from URL                             │   │
│  ├─────────────────────────────────────────────────┤   │
│  │  📷 Scan QR Code                                │   │
│  └─────────────────────────────────────────────────┘   │
│                                                         │
└─────────────────────────────────────────────────────────┘
```

### Profile Editor UI

```
┌─────────────────────────────────────────────────────────┐
│  ← Edit Profile                                  Save    │
├─────────────────────────────────────────────────────────┤
│                                                         │
│  Profile Name                                           │
│  ┌─────────────────────────────────────────────────┐   │
│  │  Privacy Essentials                             │   │
│  └─────────────────────────────────────────────────┘   │
│                                                         │
│  Description                                            │
│  ┌─────────────────────────────────────────────────┐   │
│  │  My recommended apps for privacy                │   │
│  └─────────────────────────────────────────────────┘   │
│                                                         │
│  ─────────────────────────────────────────────────────  │
│                                                         │
│  APPS (12)                                [+ Add App]   │
│                                                         │
│  COMMUNICATION                                          │
│  ┌─────────────────────────────────────────────────┐   │
│  │  ≡ [Icon] Signal            ★ Required    [✕]   │   │
│  │  ≡ [Icon] Session                         [✕]   │   │
│  └─────────────────────────────────────────────────┘   │
│                                                         │
│  WEB BROWSERS                                           │
│  ┌─────────────────────────────────────────────────┐   │
│  │  ≡ [Icon] Firefox                         [✕]   │   │
│  │  ≡ [Icon] Brave        ↔️ Alt to Firefox  [✕]   │   │
│  └─────────────────────────────────────────────────┘   │
│                                                         │
│  [+ Add Category]                                       │
│                                                         │
└─────────────────────────────────────────────────────────┘
```

### Implementation

```kotlin
// Profile data model
@Serializable
data class Profile(
    val schemaVersion: Int = 1,
    val profile: ProfileMeta,
    val apps: List<ProfileApp>,
    val categories: List<Category> = emptyList()
)

@Serializable
data class ProfileMeta(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val description: String = "",
    val author: String = "Anonymous",
    val created: Instant = Clock.System.now(),
    val updated: Instant = Clock.System.now()
)

@Serializable
data class ProfileApp(
    val packageName: String,
    val name: String,
    val category: String? = null,
    val required: Boolean = false,
    val alternativeTo: String? = null,
    val notes: String? = null
)

// Profile repository
class ProfileRepository(
    private val context: Context,
    private val json: Json
) {
    private val profilesDir = File(context.filesDir, "profiles")
    
    init { profilesDir.mkdirs() }
    
    fun getAllProfiles(): Flow<List<Profile>> = flow {
        val profiles = profilesDir.listFiles()
            ?.filter { it.extension == "json" }
            ?.mapNotNull { file ->
                try {
                    json.decodeFromString<Profile>(file.readText())
                } catch (e: Exception) {
                    null
                }
            }
            ?: emptyList()
        emit(profiles.sortedByDescending { it.profile.updated })
    }
    
    fun saveProfile(profile: Profile) {
        val file = File(profilesDir, "${profile.profile.id}.json")
        file.writeText(json.encodeToString(profile))
    }
    
    fun deleteProfile(id: String) {
        File(profilesDir, "$id.json").delete()
    }
    
    fun exportProfile(profile: Profile): Uri {
        val exportDir = File(context.cacheDir, "exports")
        exportDir.mkdirs()
        val file = File(exportDir, "${profile.profile.name.sanitize()}.aurora-profile.json")
        file.writeText(json.encodeToString(profile))
        return FileProvider.getUriForFile(context, "${context.packageName}.provider", file)
    }
    
    suspend fun importFromUrl(url: String): Profile {
        val response = httpClient.get(url)
        return json.decodeFromString(response.bodyAsText())
    }
    
    suspend fun importFromFile(uri: Uri): Profile {
        val content = context.contentResolver.openInputStream(uri)?.bufferedReader()?.readText()
            ?: throw IOException("Cannot read file")
        return json.decodeFromString(content)
    }
}
```

### Share Profile Flow

```kotlin
fun shareProfile(profile: Profile) {
    val uri = profileRepository.exportProfile(profile)
    
    val shareIntent = Intent(Intent.ACTION_SEND).apply {
        type = "application/json"
        putExtra(Intent.EXTRA_STREAM, uri)
        putExtra(Intent.EXTRA_SUBJECT, "Aurora Store Profile: ${profile.profile.name}")
        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    }
    
    context.startActivity(Intent.createChooser(shareIntent, "Share Profile"))
}
```

### File Association

```xml
<!-- AndroidManifest.xml -->
<activity android:name=".ui.profile.ProfileImportActivity"
          android:exported="true">
    <intent-filter>
        <action android:name="android.intent.action.VIEW" />
        <category android:name="android.intent.category.DEFAULT" />
        <data android:scheme="content" />
        <data android:mimeType="application/json" />
        <data android:pathPattern=".*\\.aurora-profile\\.json" />
    </intent-filter>
</activity>
```

### Acceptance Criteria
- [ ] User can create a new profile from favorites
- [ ] User can edit profile name, description, and app list
- [ ] User can mark apps as "required" vs optional
- [ ] User can define alternatives (e.g., Firefox OR Brave)
- [ ] Profiles can be exported as JSON files
- [ ] Profiles can be imported from files or URLs
- [ ] Profile files use `.aurora-profile.json` extension

---

## Implementation Roadmap

### Phase 1: Foundation (v5.0) — Weeks 1-5

| Task | Effort | Priority | Depends On |
|------|--------|----------|------------|
| Implement BatchInstallQueue class | 2 weeks | P0 | — |
| Add "Install All" to favorites screen | 1 week | P0 | BatchInstallQueue |
| Background download prefetching | 1 week | P1 | BatchInstallQueue |
| Progress UI for batch installs | 1 week | P1 | BatchInstallQueue |

### Phase 2: External Integration (v5.1) — Weeks 6-9

| Task | Effort | Priority | Depends On |
|------|--------|----------|------------|
| Define aurora:// URI scheme | 3 days | P0 | — |
| Implement intent receiver | 1 week | P0 | URI scheme |
| Security prompt for external intents | 3 days | P0 | Intent receiver |
| JSON list parser | 3 days | P1 | Intent receiver |
| Documentation for ADB usage | 2 days | P1 | Intent receiver |

### Phase 3: QR & Setup Mode (v5.2) — Weeks 10-14

| Task | Effort | Priority | Depends On |
|------|--------|----------|------------|
| QR code scanner integration | 1 week | P1 | Intent API |
| QR code generator for sharing | 3 days | P2 | — |
| Setup Mode UI | 2 weeks | P1 | BatchInstallQueue |
| Time estimation algorithm | 3 days | P2 | Setup Mode UI |

### Phase 4: Profiles (v5.3) — Weeks 15-18

| Task | Effort | Priority | Depends On |
|------|--------|----------|------------|
| Profile data model & repository | 1 week | P1 | — |
| Profile manager UI | 1 week | P1 | Repository |
| Profile editor UI | 1 week | P2 | Manager UI |
| Import/export functionality | 1 week | P1 | Repository |
| File association & sharing | 3 days | P2 | Export |

---

## Action Steps for Feasibility

### Week 1-2: Foundation
1. **Fork and audit codebase** - Understand current installer architecture
   ```bash
   git clone https://gitlab.com/AuroraOSS/AuroraStore.git
   # Review: app/src/main/java/com/aurora/store/data/installer/
   ```
2. **Prototype BatchInstallQueue** - Implement queue logic without UI
3. **Test Session Installer behavior** - Verify sequential install prompts work

### Week 3-6: Core Features
4. **Implement Feature 1** - "Install All" for favorites with queue UI
5. **Create intent receiver** - Basic aurora:// scheme handling
6. **Write integration tests** - Ensure queue handles interruptions

### Week 7-12: Polish & Integration
7. **Build Setup Mode UI** - Dedicated batch install screen
8. **Add QR scanning** - Integrate ML Kit or ZXing
9. **Implement profiles** - Local storage and UI
10. **Documentation** - Update wiki with new features
11. **Beta release** - Gather community feedback

---

## Technical Considerations

### Android API Compatibility

```kotlin
// Session Installer is available on all supported Android versions
// No special permissions required beyond INTERNET and storage

// For intent handling
<intent-filter>
    <action android:name="android.intent.action.VIEW" />
    <category android:name="android.intent.category.DEFAULT" />
    <category android:name="android.intent.category.BROWSABLE" />
    <data android:scheme="aurora" />
</intent-filter>
```

### Backward Compatibility
- All features work with Session Installer (no Shizuku required)
- Shizuku users get enhanced experience (truly silent batch install)
- Device Owner users get same enhanced experience
- Graceful degradation for older Android versions

### Privacy Considerations
- No analytics on imported lists or profiles
- All profiles stored locally only
- No server-side components required
- Optional P2P sharing via standard Android share intents

---

## Success Metrics

| Metric | Current | Target |
|--------|---------|--------|
| Apps installed per session (avg) | 3-5 | 15-20 |
| Time to install 20 apps | 45+ min | 15 min |
| Users using batch features | 0% | 30% |
| Setup abandonment rate | Unknown | Decrease 50% |

---

## Conclusion

By implementing these five features, Aurora Store can become the definitive solution for new phone setup without requiring Shizuku, root, or Device Owner mode. The core insight is that even with manual "Install" taps required, the UX can be dramatically improved through:

- Parallel downloading while user approves installs
- Clear progress indication with time estimates
- Easy list import/export via QR, URL, or file
- External triggering via ADB for automation scripts
- Reusable profiles for consistent device setups

This positions Aurora Store as not just a Play Store alternative, but as a **device setup tool** for privacy-conscious users.

---

## References

- [Aurora Store Wiki](https://auroraoss.com/wiki)
- [Android PackageInstaller API](https://developer.android.com/reference/android/content/pm/PackageInstaller)
- [Android Intent Schemes](https://developer.android.com/guide/components/intents-filters)
- [Session Installer Device Owner Mode](https://auroraoss.com/wiki) (Aurora Store 4.4.5+)
- [Shizuku GitHub](https://github.com/RikkaApps/Shizuku)
- [ML Kit Barcode Scanning](https://developers.google.com/ml-kit/vision/barcode-scanning)
