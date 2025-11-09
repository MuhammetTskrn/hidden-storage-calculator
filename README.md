# Stitch Calculator with Hidden Vault

A Flutter calculator app with a hidden vault feature for securely storing folders and notes.

## Features

### Calculator
- Standard calculator functionality with basic operations (+, -, ×, ÷)
- Secret code detection (12 * 34 / 56 =) to access hidden vault
- Clean, modern UI based on provided HTML designs

### Hidden Vault
- Secure storage for folders and text notes
- PIN protection for folders
- Automatic "Last Edited" timestamp for notes
- Context menu for file operations (Delete, Rename, Lock, Share)
- Auto-lock after 1 minute of inactivity or when app is closed
- Data stored in hidden directory (`/data/user/0/com.appname/.sysdata_randomID`)

## Security
- All vault data stored securely using flutter_secure_storage
- Hidden storage directory not visible in system file browsers
- PIN-protected folders cannot be deleted
- App always shows calculator screen first on launch

## Technical Implementation

### Backend Services
- `CalculatorService`: Handles all calculator logic and secret code detection
- `VaultService`: Manages all vault operations including storage, encryption, and security

### Data Models
- `VaultItem`: Represents folders and notes with metadata

### Screens
- `CalculatorScreen`: Main calculator interface
- `VaultScreen`: Hidden vault with folder/note grid view
- `FolderContentsScreen`: View contents of a specific folder
- `NoteEditorScreen`: Edit text notes
- `ContextMenuSheet`: Context menu for file operations

## Installation

1. Clone the repository
2. Run `flutter pub get`
3. Connect an Android device or start an emulator
4. Run `flutter run`

## Usage

1. Use the calculator normally for all calculations
2. Enter the sequence `12 * 34 / 56 =` to access the hidden vault
3. In the vault, create folders and notes using the floating action buttons
4. Long-press on any item to access the context menu
5. Lock folders with a 4-digit PIN for extra security

## Testing

Run the test suite with:
```
flutter test
```

## Dependencies

- `flutter_secure_storage`: Secure storage for sensitive data
- `shared_preferences`: Persistent storage for app settings
- `path_provider`: Access to device storage paths
- `encrypt`: Additional encryption utilities

## Platform Support

- Android only (as per requirements)
- Offline functionality (no internet required)