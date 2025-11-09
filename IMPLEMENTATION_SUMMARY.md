# Stitch Calculator with Hidden Vault - Implementation Summary

## Project Structure
```
lib/
├── main.dart
├── models/
│   └── vault_item.dart
├── screens/
│   ├── calculator_screen.dart
│   ├── folder_contents_screen.dart
│   ├── note_editor_screen.dart
│   └── vault_screen.dart
├── services/
│   ├── calculator_service.dart
│   └── vault_service.dart
└── widgets/
    └── context_menu_sheet.dart

test/
├── calculator_test.dart
└── vault_test.dart
```

## Key Features Implemented

### 1. Calculator Functionality
- Standard calculator operations (+, -, ×, ÷)
- Secret code detection (12 * 34 / 56 =) to access hidden vault
- Proper input handling and result calculation

### 2. Hidden Vault
- Secure storage using flutter_secure_storage
- Hidden directory structure (`/data/user/0/com.appname/.sysdata_randomID`)
- Folder and note management
- PIN protection for folders
- Automatic "Last Edited" timestamp for notes

### 3. Security Features
- Auto-lock after 1 minute of inactivity
- App always shows calculator screen first on launch
- Locked folders cannot be deleted
- All data stored securely

### 4. UI Components
- Calculator screen with responsive buttons
- Vault screen with grid view of folders/notes
- Folder contents screen with list view
- Note editor screen
- Context menu for file operations

## Technical Implementation Details

### Secret Code Detection
The calculator service tracks user input and detects the specific sequence `12*34/56=` to unlock the hidden vault.

### Data Storage
- Uses `flutter_secure_storage` for secure data persistence
- Hidden directory structure not visible in system file browsers
- JSON serialization for metadata storage

### Testing
- Comprehensive unit tests for calculator logic
- Tests for vault item creation and serialization
- Secret code detection verification

## Dependencies
- flutter_secure_storage: Secure storage for sensitive data
- shared_preferences: Persistent storage for app settings
- path_provider: Access to device storage paths
- encrypt: Additional encryption utilities

## Platform Support
- Android only (as per requirements)
- Offline functionality (no internet required)