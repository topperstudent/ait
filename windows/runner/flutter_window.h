#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <shellapi.h>

#include <memory>
#include <string>

#include "win32_window.h"

// A window that hosts the AIT Flutter view and exposes Win32 desktop controls.
class FlutterWindow : public Win32Window {
 public:
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  void SetupDesktopChannel();
  void SetWindowMode(const std::string& mode);
  void AddTrayIcon();
  void RemoveTrayIcon();
  void ShowTrayContextMenu();
  void RestoreFromTray();
  void SendMediaKey(const std::string& action);
  bool SetAutoLaunchRegistry(bool enabled);

  flutter::DartProject project_;
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      desktop_channel_;

  std::string current_mode_ = "expanded";
  RECT saved_expanded_rect_{0, 0, 0, 0};
  bool has_saved_expanded_rect_ = false;
  POINT saved_floating_origin_{0, 0};
  bool has_saved_floating_origin_ = false;

  NOTIFYICONDATAW tray_icon_data_{};
  bool tray_icon_added_ = false;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
