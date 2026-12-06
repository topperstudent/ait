# AIT Desktop Mode — Redesigned Progress & Architecture

## Completed Redesign & Upgrades

- [x] **Native Win32 Desktop Bridge (`windows/runner/flutter_window.cpp`)**
  - Real frameless, always-on-top, draggable compact floating window (`340x420`) and floating task execution deck (`380x510`).
  - Windows System Tray icon with context menu (`Open AIT Chat`, `Toggle Floating Assistant`, `Voice Command`, `Exit`).
  - Global Windows Hotkey (`Ctrl + Shift + Space`) to wake AIT from any focused application.
  - Native Windows media key dispatch (`play_pause`, `next`, `previous`, `stop`) and startup Registry integration.

- [x] **Python Voice Wake-Word, Win+H Dictation & PC Control Companion (`python_engine/ait_companion.py`)**
  - Real microphone capture via `sounddevice` + `SpeechRecognition` with live RMS audio level streaming to the orb.
  - Hands-free wake-word detection for **"AIT"** / **"Hey AIT"** (plus phonetic aliases).
  - Win+H-style **Speak & Type into Active Window** mode (`pyperclip` + `pyautogui`).
  - Dedicated non-blocking `pyttsx3` text-to-speech worker.
  - Full PC/laptop control: system volume, laptop screen brightness, screenshots, window focus/minimize/maximize/close, battery/CPU/RAM status, hotkeys, and lock/sleep/shutdown/restart.

- [x] **Fixed AI Brain, Planner & Workflow Engine**
  - `ClaudeService` now parses real `tool_use` blocks and conversational `text` replies cleanly.
  - `PlannerEngine` strips wake-word prefixes, handles greetings/help conversationally (no bogus folders), parses compound multi-step commands, and maps Win+H dictation & PC controls.
  - `TaskService` only gates destructive/overwrite/power actions behind confirmation; safe actions execute immediately.
  - Settings persist across restarts via `SettingsPersistenceService`.

- [x] **Redesigned Flutter Desktop UI**
  - Obsidian Charcoal + Dark Mauve + Warm Cream + Emerald/Cyan palette aligned with `assets/images/ait_logo.png`.
  - Screen 1: Expanded Chat with functional conversation switching, project workspace selector, audio-level banner, and editable speech review bar.
  - Screen 2: Real compact frameless draggable Floating Assistant with audio-reactive Animated Energy Orb.
  - Screen 3: Floating Task Execution Monitor with live step checklist, progress bar, activity log, and Emergency Stop.
  - Screen 4: Settings covering AI config, Voice & Wake-Word + Mic Test, Automation permissions, Startup preferences, and Appearance.
