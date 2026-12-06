#include "flutter_window.h"

#include <dwmapi.h>
#include <flutter/standard_method_codec.h>

#include <optional>
#include <string>

#include "flutter/generated_plugin_registrant.h"
#include "resource.h"

namespace {

constexpr UINT kTrayIconId = 1001;
constexpr UINT kWmTrayIcon = WM_APP + 101;
constexpr int kGlobalHotkeyVoiceId = 9001;

constexpr UINT kTrayMenuOpenChat = 2001;
constexpr UINT kTrayMenuToggleFloat = 2002;
constexpr UINT kTrayMenuVoiceListen = 2003;
constexpr UINT kTrayMenuExit = 2004;

#ifndef DWMWA_WINDOW_CORNER_PREFERENCE
#define DWMWA_WINDOW_CORNER_PREFERENCE 33
#endif

#ifndef DWMWCP_ROUND
#define DWMWCP_ROUND 2
#endif

#ifndef DWMWCP_DEFAULT
#define DWMWCP_DEFAULT 0
#endif

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  SetupDesktopChannel();
  AddTrayIcon();

  // Global hotkey: Ctrl+Shift+Space wakes AIT from anywhere on Windows.
  RegisterHotKey(GetHandle(), kGlobalHotkeyVoiceId,
                 MOD_CONTROL | MOD_SHIFT | MOD_NOREPEAT, VK_SPACE);

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  HWND hwnd = GetHandle();
  if (hwnd) {
    UnregisterHotKey(hwnd, kGlobalHotkeyVoiceId);
  }
  RemoveTrayIcon();
  desktop_channel_.reset();

  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

void FlutterWindow::SetupDesktopChannel() {
  desktop_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "ait/desktop",
          &flutter::StandardMethodCodec::GetInstance());

  desktop_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        const std::string& method = call.method_name();
        HWND hwnd = GetHandle();

        if (method == "setWindowMode") {
          std::string mode = "expanded";
          if (const auto* args =
                  std::get_if<flutter::EncodableMap>(call.arguments())) {
            auto it = args->find(flutter::EncodableValue("mode"));
            if (it != args->end()) {
              if (const auto* val = std::get_if<std::string>(&it->second)) {
                mode = *val;
              }
            }
          }
          SetWindowMode(mode);
          result->Success(flutter::EncodableValue(true));
        } else if (method == "startDragging") {
          if (hwnd) {
            ReleaseCapture();
            SendMessage(hwnd, WM_NCLBUTTONDOWN, HTCAPTION, 0);
          }
          result->Success(flutter::EncodableValue(true));
        } else if (method == "minimizeWindow") {
          if (hwnd) {
            ShowWindow(hwnd, SW_MINIMIZE);
          }
          result->Success(flutter::EncodableValue(true));
        } else if (method == "hideToTray") {
          AddTrayIcon();
          if (hwnd) {
            ShowWindow(hwnd, SW_HIDE);
          }
          result->Success(flutter::EncodableValue(true));
        } else if (method == "restoreWindow") {
          RestoreFromTray();
          result->Success(flutter::EncodableValue(true));
        } else if (method == "closeApp") {
          RemoveTrayIcon();
          PostQuitMessage(0);
          result->Success(flutter::EncodableValue(true));
        } else if (method == "sendMediaKey") {
          std::string action = "play_pause";
          if (const auto* args =
                  std::get_if<flutter::EncodableMap>(call.arguments())) {
            auto it = args->find(flutter::EncodableValue("action"));
            if (it != args->end()) {
              if (const auto* val = std::get_if<std::string>(&it->second)) {
                action = *val;
              }
            }
          }
          SendMediaKey(action);
          result->Success(flutter::EncodableValue(true));
        } else if (method == "setAutoLaunch") {
          bool enabled = false;
          if (const auto* args =
                  std::get_if<flutter::EncodableMap>(call.arguments())) {
            auto it = args->find(flutter::EncodableValue("enabled"));
            if (it != args->end()) {
              if (const auto* val = std::get_if<bool>(&it->second)) {
                enabled = *val;
              }
            }
          }
          bool ok = SetAutoLaunchRegistry(enabled);
          result->Success(flutter::EncodableValue(ok));
        } else {
          result->NotImplemented();
        }
      });
}

void FlutterWindow::SetWindowMode(const std::string& mode) {
  HWND hwnd = GetHandle();
  if (!hwnd) return;

  const bool target_compact = (mode == "floating" || mode == "floatingTask");
  const bool was_compact =
      (current_mode_ == "floating" || current_mode_ == "floatingTask");

  if (target_compact && !was_compact) {
    if (!IsIconic(hwnd)) {
      GetWindowRect(hwnd, &saved_expanded_rect_);
      has_saved_expanded_rect_ = true;
    }
  } else if (!target_compact && was_compact) {
    RECT r{};
    if (GetWindowRect(hwnd, &r)) {
      saved_floating_origin_ = {r.left, r.top};
      has_saved_floating_origin_ = true;
    }
  }

  current_mode_ = mode;

  HMONITOR monitor = MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST);
  UINT dpi = FlutterDesktopGetDpiForMonitor(monitor);
  double scale = static_cast<double>(dpi) / 96.0;

  RECT work_area{};
  MONITORINFO mi{};
  mi.cbSize = sizeof(MONITORINFO);
  if (GetMonitorInfo(monitor, &mi)) {
    work_area = mi.rcWork;
  } else {
    SystemParametersInfo(SPI_GETWORKAREA, 0, &work_area, 0);
  }

  if (target_compact) {
    int logical_w = (mode == "floatingTask") ? 380 : 340;
    int logical_h = (mode == "floatingTask") ? 510 : 420;
    int phys_w = static_cast<int>(logical_w * scale);
    int phys_h = static_cast<int>(logical_h * scale);

    int x = work_area.right - phys_w - static_cast<int>(24 * scale);
    int y = work_area.bottom - phys_h - static_cast<int>(24 * scale);

    if (has_saved_floating_origin_) {
      x = saved_floating_origin_.x;
      y = saved_floating_origin_.y;
      if (x + phys_w > work_area.right) x = work_area.right - phys_w - 12;
      if (y + phys_h > work_area.bottom) y = work_area.bottom - phys_h - 12;
      if (x < work_area.left) x = work_area.left + 12;
      if (y < work_area.top) y = work_area.top + 12;
    }

    LONG_PTR style = WS_POPUP | WS_VISIBLE | WS_CLIPSIBLINGS | WS_CLIPCHILDREN;
    SetWindowLongPtr(hwnd, GWL_STYLE, style);

    DWORD corner_pref = DWMWCP_ROUND;
    DwmSetWindowAttribute(hwnd, DWMWA_WINDOW_CORNER_PREFERENCE, &corner_pref,
                          sizeof(corner_pref));

    SetWindowPos(hwnd, HWND_TOPMOST, x, y, phys_w, phys_h,
                 SWP_FRAMECHANGED | SWP_SHOWWINDOW);
  } else {
    LONG_PTR style = WS_OVERLAPPEDWINDOW | WS_VISIBLE;
    SetWindowLongPtr(hwnd, GWL_STYLE, style);

    DWORD corner_pref = DWMWCP_DEFAULT;
    DwmSetWindowAttribute(hwnd, DWMWA_WINDOW_CORNER_PREFERENCE, &corner_pref,
                          sizeof(corner_pref));

    int x = 0;
    int y = 0;
    int w = static_cast<int>(1240 * scale);
    int h = static_cast<int>(760 * scale);

    if (has_saved_expanded_rect_ &&
        (saved_expanded_rect_.right - saved_expanded_rect_.left) > 500) {
      x = saved_expanded_rect_.left;
      y = saved_expanded_rect_.top;
      w = saved_expanded_rect_.right - saved_expanded_rect_.left;
      h = saved_expanded_rect_.bottom - saved_expanded_rect_.top;
    } else {
      int work_w = work_area.right - work_area.left;
      int work_h = work_area.bottom - work_area.top;
      if (w > work_w - 40) w = work_w - 40;
      if (h > work_h - 40) h = work_h - 40;
      x = work_area.left + (work_w - w) / 2;
      y = work_area.top + (work_h - h) / 2;
    }

    SetWindowPos(hwnd, HWND_NOTOPMOST, x, y, w, h,
                 SWP_FRAMECHANGED | SWP_SHOWWINDOW);
    SetForegroundWindow(hwnd);
  }
}

void FlutterWindow::AddTrayIcon() {
  if (tray_icon_added_) return;
  HWND hwnd = GetHandle();
  if (!hwnd) return;

  ZeroMemory(&tray_icon_data_, sizeof(tray_icon_data_));
  tray_icon_data_.cbSize = sizeof(NOTIFYICONDATAW);
  tray_icon_data_.hWnd = hwnd;
  tray_icon_data_.uID = kTrayIconId;
  tray_icon_data_.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
  tray_icon_data_.uCallbackMessage = kWmTrayIcon;
  tray_icon_data_.hIcon =
      LoadIcon(GetModuleHandle(nullptr), MAKEINTRESOURCE(IDI_APP_ICON));
  wcscpy_s(tray_icon_data_.szTip, L"AIT Desktop Assistant (Ctrl+Shift+Space)");

  if (Shell_NotifyIconW(NIM_ADD, &tray_icon_data_)) {
    tray_icon_added_ = true;
  }
}

void FlutterWindow::RemoveTrayIcon() {
  if (!tray_icon_added_) return;
  Shell_NotifyIconW(NIM_DELETE, &tray_icon_data_);
  tray_icon_added_ = false;
}

void FlutterWindow::RestoreFromTray() {
  HWND hwnd = GetHandle();
  if (!hwnd) return;
  if (IsIconic(hwnd)) {
    ShowWindow(hwnd, SW_RESTORE);
  } else {
    ShowWindow(hwnd, SW_SHOW);
  }
  SetForegroundWindow(hwnd);
}

void FlutterWindow::ShowTrayContextMenu() {
  HWND hwnd = GetHandle();
  if (!hwnd) return;

  POINT pt{};
  GetCursorPos(&pt);

  HMENU menu = CreatePopupMenu();
  if (!menu) return;

  AppendMenuW(menu, MF_STRING, kTrayMenuOpenChat, L"Open AIT Chat");
  AppendMenuW(menu, MF_STRING, kTrayMenuToggleFloat,
              L"Toggle Floating Assistant");
  AppendMenuW(menu, MF_STRING, kTrayMenuVoiceListen,
              L"Voice Command (Ctrl+Shift+Space)");
  AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  AppendMenuW(menu, MF_STRING, kTrayMenuExit, L"Exit AIT");

  SetForegroundWindow(hwnd);
  UINT cmd = TrackPopupMenu(menu, TPM_RETURNCMD | TPM_NONOTIFY, pt.x, pt.y, 0,
                            hwnd, nullptr);
  DestroyMenu(menu);

  if (cmd == kTrayMenuOpenChat) {
    RestoreFromTray();
    if (desktop_channel_) {
      desktop_channel_->InvokeMethod(
          "onTrayAction",
          std::make_unique<flutter::EncodableValue>("open_chat"));
    }
  } else if (cmd == kTrayMenuToggleFloat) {
    RestoreFromTray();
    if (desktop_channel_) {
      desktop_channel_->InvokeMethod(
          "onTrayAction",
          std::make_unique<flutter::EncodableValue>("toggle_float"));
    }
  } else if (cmd == kTrayMenuVoiceListen) {
    RestoreFromTray();
    if (desktop_channel_) {
      desktop_channel_->InvokeMethod(
          "onTrayAction",
          std::make_unique<flutter::EncodableValue>("voice_listen"));
    }
  } else if (cmd == kTrayMenuExit) {
    RemoveTrayIcon();
    PostQuitMessage(0);
  }
}

void FlutterWindow::SendMediaKey(const std::string& action) {
  BYTE vk = VK_MEDIA_PLAY_PAUSE;
  if (action == "next") {
    vk = VK_MEDIA_NEXT_TRACK;
  } else if (action == "prev" || action == "previous") {
    vk = VK_MEDIA_PREV_TRACK;
  } else if (action == "mute") {
    vk = VK_VOLUME_MUTE;
  } else if (action == "stop") {
    vk = VK_MEDIA_STOP;
  }

  keybd_event(vk, 0, 0, 0);
  keybd_event(vk, 0, KEYEVENTF_KEYUP, 0);
}

bool FlutterWindow::SetAutoLaunchRegistry(bool enabled) {
  HKEY hKey = nullptr;
  LONG openRes = RegOpenKeyExW(
      HKEY_CURRENT_USER,
      L"Software\\Microsoft\\Windows\\CurrentVersion\\Run", 0, KEY_SET_VALUE,
      &hKey);
  if (openRes != ERROR_SUCCESS) {
    return false;
  }

  bool success = false;
  if (enabled) {
    wchar_t exePath[MAX_PATH];
    DWORD len = GetModuleFileNameW(nullptr, exePath, MAX_PATH);
    if (len > 0) {
      std::wstring value = L"\"" + std::wstring(exePath) + L"\"";
      LONG setRes = RegSetValueExW(
          hKey, L"AITDesktopMode", 0, REG_SZ,
          reinterpret_cast<const BYTE*>(value.c_str()),
          static_cast<DWORD>((value.size() + 1) * sizeof(wchar_t)));
      success = (setRes == ERROR_SUCCESS);
    }
  } else {
    LONG delRes = RegDeleteValueW(hKey, L"AITDesktopMode");
    success = (delRes == ERROR_SUCCESS || delRes == ERROR_FILE_NOT_FOUND);
  }

  RegCloseKey(hKey);
  return success;
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;

    case WM_HOTKEY:
      if (wparam == kGlobalHotkeyVoiceId) {
        RestoreFromTray();
        if (desktop_channel_) {
          desktop_channel_->InvokeMethod(
              "onGlobalHotkey",
              std::make_unique<flutter::EncodableValue>("voice_wake"));
        }
        return 0;
      }
      break;

    case kWmTrayIcon:
      if (lparam == WM_LBUTTONUP || lparam == WM_LBUTTONDBLCLK) {
        RestoreFromTray();
        if (desktop_channel_) {
          desktop_channel_->InvokeMethod(
              "onTrayAction",
              std::make_unique<flutter::EncodableValue>("restore"));
        }
        return 0;
      } else if (lparam == WM_RBUTTONUP || lparam == WM_CONTEXTMENU) {
        ShowTrayContextMenu();
        return 0;
      }
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
