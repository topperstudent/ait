"""
AIT Desktop Companion Engine (Python)
-------------------------------------
Provides real Windows microphone capture (sounddevice + SpeechRecognition),
hands-free wake-word detection ("AIT" / "Hey AIT"), Win+H-style dictation &
speak-to-type into any active window, offline/online TTS, and full PC/laptop
control over newline-delimited JSON stdin/stdout RPC.
"""

from __future__ import annotations

import ctypes
import datetime
import json
import os
import queue
import re
import shutil
import subprocess
import sys
import threading
import time
import webbrowser
from pathlib import Path
from typing import Any

import numpy as np
import psutil
import pyautogui
import pygetwindow as gw
import pyperclip
import pyttsx3
import sounddevice as sd
import speech_recognition as sr
import win32gui
import win32con

pyautogui.FAILSAFE = True
pyautogui.PAUSE = 0.05

SAMPLE_RATE = 16000
CHANNELS = 1
BLOCK_SIZE = 1600  # 100ms chunks

_OUT_LOCK = threading.Lock()


def emit(event_type: str, **payload: Any) -> None:
    """Thread-safe JSON-line event emitter to Flutter."""
    msg = {"type": event_type, **payload}
    with _OUT_LOCK:
        sys.stdout.write(json.dumps(msg, ensure_ascii=False) + "\n")
        sys.stdout.flush()


class TtsWorker:
    """Dedicated thread for non-blocking pyttsx3 speech synthesis."""

    def __init__(self) -> None:
        self._queue: queue.Queue[tuple[str, int]] = queue.Queue()
        self._stop_flag = threading.Event()
        self._rate = 185
        self._thread = threading.Thread(target=self._run, daemon=True)
        self._thread.start()

    def speak(self, text: str, rate: int = 185) -> None:
        clean = re.sub(r"[*_`#✅⚠️🎙️⚡✨🔊🔇📸🔒]+", "", text).strip()
        if not clean:
            return
        # Keep spoken replies crisp on desktop.
        if len(clean) > 260:
            clean = clean[:257].rsplit(" ", 1)[0] + "..."
        self._queue.put((clean, rate))

    def stop(self) -> None:
        while not self._queue.empty():
            try:
                self._queue.get_nowait()
            except queue.Empty:
                break
        self._stop_flag.set()

    def _run(self) -> None:
        engine = None
        try:
            engine = pyttsx3.init()
        except Exception as exc:
            emit("tts_error", message=str(exc))
            return

        while True:
            text, rate = self._queue.get()
            self._stop_flag.clear()
            try:
                engine.setProperty("rate", max(110, min(260, rate)))
                emit("tts_state", speaking=True)
                engine.say(text)
                engine.runAndWait()
            except Exception as exc:
                emit("tts_error", message=str(exc))
            finally:
                emit("tts_state", speaking=False)


class VoiceEngine:
    """
    Captures microphone audio via sounddevice, computes real-time RMS level,
    detects speech segments via energy VAD, and recognizes speech using
    SpeechRecognition (with wake-word matching for "AIT").
    """

    WAKE_EXACT = {
        "ait",
        "a i t",
        "a.i.t",
        "a.i.t.",
        "hey ait",
        "hi ait",
        "ok ait",
        "okay ait",
        "hello ait",
        "yo ait",
        "ait assistant",
    }
    WAKE_PREFIXES = (
        "hey ait",
        "hi ait",
        "ok ait",
        "okay ait",
        "hello ait",
        "hey eight",
        "hi eight",
        "ok eight",
        "okay eight",
        "hey ate",
        "hey it",
        "hey aid",
        "a i t",
        "a.i.t",
        "ait",
        "eight",
        "ate",
    )

    def __init__(self) -> None:
        self.recognizer = sr.Recognizer()
        self.wake_enabled = False
        self.active_mode: str | None = None  # None | 'command' | 'dictate'
        self._cancel_active = threading.Event()
        self._wake_pause = threading.Event()
        self._lock = threading.Lock()
        self._ambient_rms = 320.0
        self._mic_available = self._check_microphone()
        self._wake_thread = threading.Thread(target=self._wake_loop, daemon=True)
        self._wake_thread.start()

    def _check_microphone(self) -> bool:
        try:
            devices = sd.query_devices()
            has_input = any(d.get("max_input_channels", 0) > 0 for d in devices)
            if has_input:
                default_in = sd.default.device[0]
                dev_name = (
                    devices[default_in]["name"]
                    if isinstance(default_in, int) and 0 <= default_in < len(devices)
                    else "Default Microphone"
                )
                emit("voice_ready", available=True, device=dev_name)
                return True
        except Exception as exc:
            emit("voice_ready", available=False, error=str(exc))
            return False
        emit("voice_ready", available=False, error="No microphone input device detected.")
        return False

    def set_wake_word(self, enabled: bool) -> None:
        self.wake_enabled = enabled
        emit("wake_status", enabled=enabled, available=self._mic_available)

    def start_active_listen(self, mode: str = "command") -> None:
        """Starts active Win+H-style speech capture in 'command' or 'dictate' mode."""
        if not self._mic_available:
            self._mic_available = self._check_microphone()
        if not self._mic_available:
            emit(
                "voice_error",
                message="No active microphone found. Check Windows Privacy > Microphone settings.",
            )
            return

        with self._lock:
            self._cancel_active.clear()
            self.active_mode = mode
            self._wake_pause.set()

        threading.Thread(target=self._capture_active_phrase, args=(mode,), daemon=True).start()

    def stop_active_listen(self) -> None:
        self._cancel_active.set()
        self.active_mode = None
        self._wake_pause.clear()
        emit("listening_state", active=False, mode="idle")

    def _record_utterance(
        self,
        max_seconds: float,
        silence_limit: float,
        wait_for_speech_seconds: float,
        emit_levels: bool,
        cancel_event: threading.Event,
    ) -> bytes | None:
        frames: list[np.ndarray] = []
        heard_speech = False
        silence_elapsed = 0.0
        total_elapsed = 0.0
        chunk_sec = BLOCK_SIZE / SAMPLE_RATE

        # Dynamic threshold above ambient floor
        threshold = max(260.0, self._ambient_rms * 1.9)

        try:
            with sd.InputStream(
                samplerate=SAMPLE_RATE,
                channels=CHANNELS,
                dtype="int16",
                blocksize=BLOCK_SIZE,
            ) as stream:
                while total_elapsed < max_seconds:
                    if cancel_event.is_set():
                        return None

                    data, _overflowed = stream.read(BLOCK_SIZE)
                    mono = data[:, 0]
                    rms = float(np.sqrt(np.mean(mono.astype(np.float32) ** 2)))

                    if not heard_speech:
                        # Gently adapt ambient floor while quiet
                        if rms < threshold:
                            self._ambient_rms = 0.9 * self._ambient_rms + 0.1 * rms
                            threshold = max(240.0, self._ambient_rms * 1.85)

                    if emit_levels:
                        norm = min(1.0, max(0.0, (rms - 120.0) / 3200.0))
                        emit("audio_level", level=round(norm, 3))

                    if rms >= threshold:
                        if not heard_speech:
                            heard_speech = True
                            if emit_levels:
                                emit("speech_detected", detected=True)
                        silence_elapsed = 0.0
                        frames.append(mono.copy())
                    elif heard_speech:
                        silence_elapsed += chunk_sec
                        frames.append(mono.copy())
                        if silence_elapsed >= silence_limit:
                            break
                    else:
                        if total_elapsed >= wait_for_speech_seconds:
                            return None

                    total_elapsed += chunk_sec
        except Exception as exc:
            if emit_levels:
                emit("voice_error", message=f"Microphone stream error: {exc}")
            return None

        if not heard_speech or len(frames) < 3:
            return None

        pcm = np.concatenate(frames).tobytes()
        return pcm

    def _transcribe_pcm(self, pcm_bytes: bytes) -> str:
        audio = sr.AudioData(pcm_bytes, SAMPLE_RATE, 2)
        try:
            text = self.recognizer.recognize_google(audio, language="en-US")
            return text.strip()
        except sr.UnknownValueError:
            return ""
        except sr.RequestError:
            # Offline Windows Speech fallback if internet unavailable
            return self._offline_sapi_fallback(audio)
        except Exception:
            return ""

    def _offline_sapi_fallback(self, audio: sr.AudioData) -> str:
        try:
            import tempfile
            wav_bytes = audio.get_wav_data()
            with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
                tf.write(wav_bytes)
                wav_path = tf.name
            ps = (
                "Add-Type -AssemblyName System.Speech; "
                "$r = New-Object System.Speech.Recognition.SpeechRecognitionEngine; "
                f"$r.SetInputToWaveFile('{wav_path}'); "
                "$r.LoadGrammar((New-Object System.Speech.Recognition.DictationGrammar)); "
                "$res = $r.Recognize(); "
                "if ($res) { Write-Output $res.Text }"
            )
            proc = subprocess.run(
                ["powershell", "-NoProfile", "-Command", ps],
                capture_output=True,
                text=True,
                timeout=6,
            )
            os.unlink(wav_path)
            return proc.stdout.strip()
        except Exception:
            return ""

    def _capture_active_phrase(self, mode: str) -> None:
        emit("listening_state", active=True, mode=mode)
        pcm = self._record_utterance(
            max_seconds=12.0,
            silence_limit=1.15,
            wait_for_speech_seconds=7.0,
            emit_levels=True,
            cancel_event=self._cancel_active,
        )

        if self._cancel_active.is_set():
            self._wake_pause.clear()
            return

        if pcm is None:
            emit("listening_state", active=False, mode="idle")
            emit("transcript", text="", mode=mode, empty=True)
            self.active_mode = None
            self._wake_pause.clear()
            return

        emit("listening_state", active=False, mode="transcribing")
        text = self._transcribe_pcm(pcm)
        self.active_mode = None
        self._wake_pause.clear()

        if not text:
            emit("transcript", text="", mode=mode, empty=True)
            return

        # Strip accidental wake word prefix if user repeated "Hey AIT ..."
        _, stripped = self._match_wake_word(text)
        final_text = stripped if stripped else text
        emit("transcript", text=final_text, raw=text, mode=mode, empty=False)

    def _match_wake_word(self, text: str) -> tuple[bool, str]:
        cleaned = re.sub(r"[^\w\s.]", " ", text.lower()).strip()
        cleaned = re.sub(r"\s+", " ", cleaned)

        if cleaned in self.WAKE_EXACT:
            return True, ""

        for prefix in sorted(self.WAKE_PREFIXES, key=len, reverse=True):
            if cleaned == prefix:
                return True, ""
            if cleaned.startswith(prefix + " "):
                # Extract original-case remainder from text
                tokens = prefix.split()
                pattern = r"^\s*[^\w]*" + r"[\W_]+".join(re.escape(t) for t in tokens) + r"[\W_]*"
                remainder = re.sub(pattern, "", text, count=1, flags=re.IGNORECASE).strip(" ,.:;-")
                return True, remainder

        # Check if "ait" appears as a standalone word near start
        if re.search(r"\b(ait|a\.i\.t)\b", cleaned):
            remainder = re.sub(r"^.*?\b(ait|a\.i\.t)\b", "", text, count=1, flags=re.IGNORECASE).strip(" ,.:;-")
            return True, remainder

        return False, ""

    def _wake_loop(self) -> None:
        dummy_cancel = threading.Event()
        while True:
            if not self.wake_enabled or not self._mic_available or self._wake_pause.is_set():
                time.sleep(0.25)
                continue

            pcm = self._record_utterance(
                max_seconds=4.5,
                silence_limit=0.75,
                wait_for_speech_seconds=3.0,
                emit_levels=False,
                cancel_event=dummy_cancel,
            )
            if pcm is None or not self.wake_enabled or self._wake_pause.is_set():
                continue

            text = self._transcribe_pcm(pcm)
            if not text:
                continue

            matched, remainder = self._match_wake_word(text)
            if matched:
                emit(
                    "wake_detected",
                    raw=text,
                    command=remainder,
                )


class PcController:
    """Executes safe, verified Windows PC & laptop control operations."""

    SAFE_KEYS = {
        "enter", "tab", "esc", "escape", "space", "backspace", "delete",
        "up", "down", "left", "right", "home", "end", "pageup", "pagedown",
        "ctrl", "alt", "shift", "win", "printscreen",
        "f1", "f2", "f3", "f4", "f5", "f6", "f7", "f8", "f9", "f10", "f11", "f12",
        *{chr(c) for c in range(ord("a"), ord("z") + 1)},
        *{str(d) for d in range(10)},
    }

    @staticmethod
    def _desktop_dir() -> Path:
        return Path(os.environ.get("USERPROFILE", str(Path.home()))) / "Desktop"

    @staticmethod
    def type_into_active_window(text: str, press_enter: bool = False) -> dict[str, Any]:
        if not text:
            return {"success": False, "message": "Nothing to type."}
        try:
            previous = ""
            try:
                previous = pyperclip.paste()
            except Exception:
                previous = ""

            pyperclip.copy(text)
            time.sleep(0.06)
            pyautogui.hotkey("ctrl", "v")
            if press_enter:
                time.sleep(0.05)
                pyautogui.press("enter")

            # Restore clipboard politely after a brief pause
            if previous:
                def _restore() -> None:
                    time.sleep(0.4)
                    try:
                        pyperclip.copy(previous)
                    except Exception:
                        pass
                threading.Thread(target=_restore, daemon=True).start()

            return {
                "success": True,
                "message": f'Dictated into active window: "{text}"',
            }
        except Exception as exc:
            return {"success": False, "message": f"Failed to type text: {exc}"}

    @classmethod
    def press_hotkey(cls, keys: list[str]) -> dict[str, Any]:
        norm = [k.strip().lower() for k in keys if k.strip()]
        if not norm:
            return {"success": False, "message": "No keys provided."}
        for k in norm:
            if k not in cls.SAFE_KEYS:
                return {"success": False, "message": f"Blocked unsupported key: {k}"}
        try:
            if len(norm) == 1:
                pyautogui.press(norm[0])
            else:
                pyautogui.hotkey(*norm)
            return {
                "success": True,
                "message": f"Pressed shortcut: {' + '.join(k.upper() for k in norm)}",
            }
        except Exception as exc:
            return {"success": False, "message": f"Hotkey error: {exc}"}

    @staticmethod
    def system_volume(action: str, steps: int = 5) -> dict[str, Any]:
        VK_VOLUME_MUTE = 0xAD
        VK_VOLUME_DOWN = 0xAE
        VK_VOLUME_UP = 0xAF
        user32 = ctypes.windll.user32

        act = action.lower().strip()
        try:
            if act == "mute":
                user32.keybd_event(VK_VOLUME_MUTE, 0, 0, 0)
                user32.keybd_event(VK_VOLUME_MUTE, 0, 2, 0)
                return {"success": True, "message": "Toggled system volume mute."}
            elif act in ("up", "increase"):
                for _ in range(max(1, min(25, steps))):
                    user32.keybd_event(VK_VOLUME_UP, 0, 0, 0)
                    user32.keybd_event(VK_VOLUME_UP, 0, 2, 0)
                return {"success": True, "message": "Increased system volume."}
            elif act in ("down", "decrease"):
                for _ in range(max(1, min(25, steps))):
                    user32.keybd_event(VK_VOLUME_DOWN, 0, 0, 0)
                    user32.keybd_event(VK_VOLUME_DOWN, 0, 2, 0)
                return {"success": True, "message": "Decreased system volume."}
            return {"success": False, "message": f"Unknown volume action: {action}"}
        except Exception as exc:
            return {"success": False, "message": f"Volume error: {exc}"}

    @staticmethod
    def set_brightness(level: int) -> dict[str, Any]:
        clamped = max(10, min(100, int(level)))
        try:
            ps = (
                f"(Get-WmiObject -Namespace root/WMI -Class WmiMonitorBrightnessMethods)"
                f".WmiSetBrightness(1, {clamped})"
            )
            proc = subprocess.run(
                ["powershell", "-NoProfile", "-Command", ps],
                capture_output=True,
                text=True,
                timeout=5,
            )
            if proc.returncode == 0:
                return {"success": True, "message": f"Screen brightness set to {clamped}%."}
            return {
                "success": False,
                "message": "Brightness control is only supported on internal laptop displays.",
            }
        except Exception as exc:
            return {"success": False, "message": f"Brightness error: {exc}"}

    @classmethod
    def take_screenshot(cls, save_dir: str | None = None) -> dict[str, Any]:
        try:
            target_dir = Path(save_dir) if save_dir else cls._desktop_dir()
            target_dir.mkdir(parents=True, exist_ok=True)
            stamp = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
            out_path = target_dir / f"AIT_Screenshot_{stamp}.png"
            img = pyautogui.screenshot()
            img.save(str(out_path))
            return {
                "success": True,
                "message": f"Screenshot saved to {out_path}",
                "path": str(out_path),
            }
        except Exception as exc:
            return {"success": False, "message": f"Screenshot failed: {exc}"}

    @staticmethod
    def system_status() -> dict[str, Any]:
        try:
            cpu = psutil.cpu_percent(interval=0.2)
            mem = psutil.virtual_memory()
            battery = psutil.sensors_battery()
            active_hwnd = win32gui.GetForegroundWindow()
            active_title = win32gui.GetWindowText(active_hwnd) if active_hwnd else "Desktop"

            bat_str = "AC Power (Desktop)"
            if battery is not None:
                plug = "Charging" if battery.power_plugged else "On Battery"
                bat_str = f"{battery.percent:.0f}% ({plug})"

            summary = (
                f"CPU: {cpu:.0f}% | RAM: {mem.percent:.0f}% "
                f"({mem.used / (1024**3):.1f}/{mem.total / (1024**3):.1f} GB) | "
                f"Battery: {bat_str} | Active Window: {active_title or 'None'}"
            )
            return {
                "success": True,
                "message": summary,
                "cpu": cpu,
                "ram_percent": mem.percent,
                "battery": bat_str,
                "active_window": active_title,
            }
        except Exception as exc:
            return {"success": False, "message": f"System status failed: {exc}"}

    @staticmethod
    def window_control(action: str, title_query: str = "") -> dict[str, Any]:
        act = action.lower().strip()
        try:
            if act == "list":
                titles = [t for t in gw.getAllTitles() if t.strip()]
                return {
                    "success": True,
                    "message": f"Open windows ({len(titles)}): " + ", ".join(titles[:10]),
                    "windows": titles,
                }
            if act == "show_desktop":
                pyautogui.hotkey("win", "d")
                return {"success": True, "message": "Minimized all windows (Show Desktop)."}

            matches = [w for w in gw.getAllWindows() if title_query.lower() in w.title.lower() and w.title.strip()]
            if not matches:
                return {"success": False, "message": f'No open window matching "{title_query}".'}

            win = matches[0]
            if act in ("focus", "switch", "activate"):
                if win.isMinimized:
                    win.restore()
                win.activate()
                return {"success": True, "message": f'Focused window: "{win.title}"'}
            elif act == "minimize":
                win.minimize()
                return {"success": True, "message": f'Minimized window: "{win.title}"'}
            elif act == "maximize":
                win.maximize()
                return {"success": True, "message": f'Maximized window: "{win.title}"'}
            elif act == "close":
                win.close()
                return {"success": True, "message": f'Closed window: "{win.title}"'}
            return {"success": False, "message": f"Unknown window action: {action}"}
        except Exception as exc:
            return {"success": False, "message": f"Window control error: {exc}"}

    @staticmethod
    def power_action(action: str) -> dict[str, Any]:
        act = action.lower().strip()
        try:
            if act == "lock":
                ctypes.windll.user32.LockWorkStation()
                return {"success": True, "message": "PC workstation locked."}
            elif act == "sleep":
                subprocess.Popen(["rundll32.exe", "powrprof.dll,SetSuspendState", "0,1,0"])
                return {"success": True, "message": "Putting PC to sleep."}
            elif act == "shutdown":
                subprocess.Popen(["shutdown", "/s", "/t", "5"])
                return {"success": True, "message": "PC will shut down in 5 seconds."}
            elif act == "restart":
                subprocess.Popen(["shutdown", "/r", "/t", "5"])
                return {"success": True, "message": "PC will restart in 5 seconds."}
            return {"success": False, "message": f"Unknown power action: {action}"}
        except Exception as exc:
            return {"success": False, "message": f"Power action error: {exc}"}

    @staticmethod
    def launch_application(app_name: str, target_path: str | None = None) -> dict[str, Any]:
        key = app_name.lower().strip()
        user_profile = os.environ.get("USERPROFILE", "")
        local_app = os.environ.get("LOCALAPPDATA", "")

        known_paths: dict[str, list[str]] = {
            "vscode": [
                str(Path(local_app) / "Programs" / "Microsoft VS Code" / "Code.exe"),
                r"C:\Program Files\Microsoft VS Code\Code.exe",
                "code",
            ],
            "vs code": [
                str(Path(local_app) / "Programs" / "Microsoft VS Code" / "Code.exe"),
                r"C:\Program Files\Microsoft VS Code\Code.exe",
                "code",
            ],
            "android studio": [
                r"C:\Program Files\Android\Android Studio\bin\studio64.exe",
                str(Path(local_app) / "Programs" / "Android Studio" / "bin" / "studio64.exe"),
                "studio64.exe",
            ],
            "chrome": [
                r"C:\Program Files\Google\Chrome\Application\chrome.exe",
                r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
                "chrome",
            ],
            "edge": [
                r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
                "msedge",
            ],
            "notepad": ["notepad.exe"],
            "calculator": ["calc.exe"],
            "calc": ["calc.exe"],
            "explorer": ["explorer.exe"],
            "terminal": ["wt.exe", "cmd.exe"],
            "cmd": ["cmd.exe"],
            "powershell": ["powershell.exe"],
            "spotify": [
                str(Path(os.environ.get("APPDATA", "")) / "Spotify" / "Spotify.exe"),
                "spotify:",
            ],
            "whatsapp": ["whatsapp:"],
            "settings": ["ms-settings:"],
            "task manager": ["taskmgr.exe"],
            "paint": ["mspaint.exe"],
            "word": ["winword.exe"],
            "excel": ["excel.exe"],
            "powerpoint": ["powerpnt.exe"],
        }

        candidates = known_paths.get(key, [app_name])
        for cand in candidates:
            try:
                if cand.endswith(":"):
                    os.startfile(cand)  # type: ignore[attr-defined]
                    return {"success": True, "message": f"Launched {app_name}."}
                if os.path.exists(cand) or shutil.which(cand):
                    cmd = [cand, target_path] if target_path else [cand]
                    subprocess.Popen(cmd, shell=False)
                    return {
                        "success": True,
                        "message": f"Launched {app_name}" + (f" ({target_path})" if target_path else ""),
                    }
            except Exception:
                continue

        # Fallback: Windows shell start
        try:
            if target_path:
                subprocess.Popen(["cmd", "/c", "start", "", app_name, target_path], shell=False)
            else:
                subprocess.Popen(["cmd", "/c", "start", "", app_name], shell=False)
            return {"success": True, "message": f"Attempted launch of {app_name}."}
        except Exception as exc:
            return {"success": False, "message": f'Failed to open "{app_name}": {exc}'}

    @staticmethod
    def open_url(url: str) -> dict[str, Any]:
        target = url.strip()
        if not target.startswith(("http://", "https://")):
            target = "https://" + target
        try:
            webbrowser.open(target)
            return {"success": True, "message": f"Opened {target} in browser."}
        except Exception as exc:
            return {"success": False, "message": f"Failed to open URL: {exc}"}


def handle_rpc(msg: dict[str, Any], voice: VoiceEngine, tts: TtsWorker) -> None:
    req_id = msg.get("id")
    cmd = msg.get("cmd", "")
    args = msg.get("args", {}) or {}

    if cmd == "ping":
        emit("rpc_result", id=req_id, ok=True, result={"pong": True})
    elif cmd == "set_wake_word":
        voice.set_wake_word(bool(args.get("enabled", True)))
        emit("rpc_result", id=req_id, ok=True, result={"enabled": voice.wake_enabled})
    elif cmd == "start_listening":
        mode = str(args.get("mode", "command"))
        voice.start_active_listen(mode=mode)
        emit("rpc_result", id=req_id, ok=True, result={"listening": True, "mode": mode})
    elif cmd == "stop_listening":
        voice.stop_active_listen()
        emit("rpc_result", id=req_id, ok=True, result={"listening": False})
    elif cmd == "speak":
        tts.speak(str(args.get("text", "")), int(args.get("rate", 185)))
        emit("rpc_result", id=req_id, ok=True, result={"queued": True})
    elif cmd == "stop_speaking":
        tts.stop()
        emit("rpc_result", id=req_id, ok=True, result={"stopped": True})
    elif cmd == "pc_action":
        action = str(args.get("action", ""))
        res = dispatch_pc_action(action, args)
        emit("rpc_result", id=req_id, ok=res.get("success", False), result=res)
    else:
        emit("rpc_result", id=req_id, ok=False, result={"success": False, "message": f"Unknown cmd: {cmd}"})


def dispatch_pc_action(action: str, args: dict[str, Any]) -> dict[str, Any]:
    if action == "type_text":
        return PcController.type_into_active_window(
            str(args.get("text", "")),
            bool(args.get("press_enter", False)),
        )
    if action == "press_hotkey":
        keys = args.get("keys", [])
        if isinstance(keys, str):
            keys = [k.strip() for k in keys.replace("+", " ").split()]
        return PcController.press_hotkey(list(keys))
    if action == "system_volume":
        return PcController.system_volume(
            str(args.get("volume_action", "mute")),
            int(args.get("steps", 5)),
        )
    if action == "set_brightness":
        return PcController.set_brightness(int(args.get("level", 70)))
    if action == "take_screenshot":
        return PcController.take_screenshot(args.get("save_dir"))
    if action == "system_status":
        return PcController.system_status()
    if action == "window_control":
        return PcController.window_control(
            str(args.get("window_action", "list")),
            str(args.get("title", "")),
        )
    if action == "power_action":
        return PcController.power_action(str(args.get("power_action", "lock")))
    if action == "launch_app":
        return PcController.launch_application(
            str(args.get("app_name", "")),
            args.get("target_path"),
        )
    if action == "open_url":
        return PcController.open_url(str(args.get("url", "")))
    return {"success": False, "message": f"Unknown pc_action: {action}"}


def main() -> None:
    tts = TtsWorker()
    voice = VoiceEngine()
    emit("companion_started", pid=os.getpid())

    workers: list[threading.Thread] = []
    for raw_line in sys.stdin:
        line = raw_line.strip()
        if not line:
            continue
        try:
            msg = json.loads(line)
        except json.JSONDecodeError as exc:
            emit("error", message=f"Invalid JSON input: {exc}")
            continue

        if msg.get("cmd") == "shutdown":
            break

        t = threading.Thread(target=handle_rpc, args=(msg, voice, tts), daemon=True)
        t.start()
        workers.append(t)
        workers = [w for w in workers if w.is_alive()]

    for w in workers:
        w.join(timeout=5.0)


if __name__ == "__main__":
    main()
