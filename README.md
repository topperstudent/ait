# AIT — Windows Desktop AI & Voice PC Automation Assistant

AIT is a futuristic, local-first Windows Desktop AI & Voice Agent built with **Flutter Windows**, a **native Win32 C++ desktop bridge**, and a **Python local voice & PC automation companion**.

![AIT Logo](assets/images/ait_logo.png)

---

## Core Experience

- **Hands-Free Wake Word ("AIT" / "Hey AIT")**: Say *"AIT"* or *"Hey AIT"* anytime to wake the assistant and execute commands or start dictation.
- **Win+H Style Speak & Type Anywhere**: Press `Ctrl + Shift + Space` globally from any Windows app (or toggle **Win+H Type Mode**) to speak and transcribe directly into your active cursor or review/edit before executing.
- **Real Frameless Always-on-Top Floating Orb (`Ctrl + M`)**: Shrinks the actual Windows window into a compact draggable desktop orb with audio-reactive waveforms, quick voice controls, and minimize/tray controls.
- **Full Windows PC & Laptop Control**:
  - System status (Battery, CPU, RAM, active window)
  - Volume (`up`, `down`, `mute`), Screen Brightness (`10–100%`), Screenshots
  - Window management (`list`, `focus`, `minimize`, `maximize`, `close`, `show desktop`)
  - Media playback keys (`play/pause`, `next`, `previous`)
  - Keyboard shortcuts & Win+H text typing into active windows
  - File & Workspace automation (create folders/files, list, rename, search, organize folder, create Flutter projects, delete with confirmation)
  - App & Browser launching (VS Code, Android Studio, Chrome, Edge, Terminal, Notepad, Calculator, YouTube, Google Search)

---

## Keyboard Shortcuts

- `Ctrl + Shift + Space` — **Global Windows Hotkey**: Wake AIT & toggle voice capture from any app
- `Ctrl + Space` — Toggle voice capture inside AIT
- `Ctrl + M` — Toggle between Expanded Chat and Compact Floating Orb
- `Ctrl + N` — Start a new conversation
- `Escape` — Stop listening or return to Expanded Chat

---

## Running & Testing on Windows

### Prerequisites
- Flutter SDK (Windows desktop enabled)
- Python 3.10+ with `sounddevice`, `SpeechRecognition`, `pyttsx3`, `pyautogui`, `pygetwindow`, `psutil`, `pyperclip`, `pywin32`, `numpy`

### Run Unit & Widget Tests
```powershell
flutter pub get
flutter test
```

### Run the Desktop App
```powershell
flutter run -d windows
```

### Build Windows Release Executable
```powershell
flutter build windows --release
```
