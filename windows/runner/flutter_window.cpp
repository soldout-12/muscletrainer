#include "flutter_window.h"

#include <optional>
#include <shellapi.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include "ai_vault.h"
#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  RegisterAiVault(flutter_controller_->engine()->messenger());

  using Value = flutter::EncodableValue;
  flutter::MethodChannel<Value> about(
      flutter_controller_->engine()->messenger(),
      "com.hiroshi.muscletrainer/about",
      &flutter::StandardMethodCodec::GetInstance());
  about.SetMethodCallHandler([](const auto& call, auto result) {
    if (call.method_name() == "version") {
      result->Success(Value(FLUTTER_VERSION));
      return;
    }
    if (call.method_name() != "open") {
      result->NotImplemented();
      return;
    }
    const auto* url = call.arguments()
                          ? std::get_if<std::string>(call.arguments())
                          : nullptr;
    if (!url || (*url != "https://techatlas.top/" &&
                 *url != "https://github.com/soldout-12/muscletrainer")) {
      result->Error("INVALID_LINK", "Unknown destination");
      return;
    }
    const auto status = ShellExecuteA(nullptr, "open", url->c_str(),
                                      nullptr, nullptr, SW_SHOWNORMAL);
    result->Success(Value(reinterpret_cast<INT_PTR>(status) > 32));
  });
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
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
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
