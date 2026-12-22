#ifndef NOMINMAX
#define NOMINMAX
#endif

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>
#include <commctrl.h>
#include <shobjidl.h>

#include <algorithm>
#include <cstdlib>
#include <utility>

#include "flutter_window.h"
#include "resource.h"
#include "utils.h"

namespace {
// Keep this value in sync with the installer shortcuts.
constexpr wchar_t kAppId[] = L"ViettelKhuVuc.VinhHung";
constexpr wchar_t kTitle[] = L"Viettel Khu V\u1ef1c";

LRESULT CALLBACK DesktopProc(HWND hwnd, UINT message, WPARAM wparam,
                             LPARAM lparam, UINT_PTR id, DWORD_PTR) {
  if (message == WM_GETMINMAXINFO) {
    const LRESULT result = DefSubclassProc(hwnd, message, wparam, lparam);
    auto* bounds = reinterpret_cast<MINMAXINFO*>(lparam);
    const int dpi = static_cast<int>(GetDpiForWindow(hwnd));
    MONITORINFO monitor{};
    monitor.cbSize = sizeof(monitor);
    if (GetMonitorInfoW(MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST),
                        &monitor)) {
      const RECT& area = monitor.rcWork;
      bounds->ptMinTrackSize.x =
          std::min<LONG>(MulDiv(520, dpi, 96), area.right - area.left);
      bounds->ptMinTrackSize.y =
          std::min<LONG>(MulDiv(460, dpi, 96), area.bottom - area.top);
    }
    return result;
  }
  if (message == WM_NCDESTROY) {
    RemoveWindowSubclass(hwnd, DesktopProc, id);
  }
  return DefSubclassProc(hwnd, message, wparam, lparam);
}

void ApplyBrand(HWND hwnd, HINSTANCE instance) {
  const UINT dpi = GetDpiForWindow(hwnd);
  for (int size : {ICON_SMALL, ICON_BIG}) {
    const int px = GetSystemMetricsForDpi(
        size == ICON_SMALL ? SM_CXSMICON : SM_CXICON, dpi);
    HANDLE icon = LoadImageW(instance, MAKEINTRESOURCEW(IDI_APP_ICON),
                            IMAGE_ICON, px, px, LR_SHARED);
    if (icon) {
      SendMessageW(hwnd, WM_SETICON, size, reinterpret_cast<LPARAM>(icon));
    }
  }
  SetWindowSubclass(hwnd, DesktopProc, 1, 0);
}
}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE,
                       _In_ wchar_t*, _In_ int) {
  if (!AttachConsole(ATTACH_PARENT_PROCESS) && IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }
  const HRESULT com = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  SetCurrentProcessExplicitAppUserModelID(kAppId);
  flutter::DartProject project(L"data");
  project.set_dart_entrypoint_arguments(GetCommandLineArguments());
  FlutterWindow window(project);

  // The Flutter runner expects logical pixels and applies the monitor scale.
  MONITORINFO primary{};
  primary.cbSize = sizeof(primary);
  if (!GetMonitorInfoW(MonitorFromPoint({0, 0}, MONITOR_DEFAULTTOPRIMARY),
                       &primary)) {
    primary.rcWork = {0, 0, 1024, 720};
  }
  const RECT& area = primary.rcWork;
  const int dpi = static_cast<int>(GetDpiForSystem());
  const int available_width = MulDiv(area.right - area.left, 96, dpi);
  const int available_height = MulDiv(area.bottom - area.top, 96, dpi);
  const int width = std::min(1200, available_width - 32);
  const int height = std::min(820, available_height - 32);
  Win32Window::Point origin(MulDiv(area.left, 96, dpi) +
                                (available_width - width) / 2,
                            MulDiv(area.top, 96, dpi) +
                                (available_height - height) / 2);
  Win32Window::Size size(width, height);
  if (!window.Create(kTitle, origin, size)) {
    if (SUCCEEDED(com)) CoUninitialize();
    return EXIT_FAILURE;
  }
  ApplyBrand(window.GetHandle(), instance);
  window.SetQuitOnClose(true);
  MSG message{};
  while (GetMessageW(&message, nullptr, 0, 0) > 0) {
    TranslateMessage(&message);
    DispatchMessageW(&message);
  }
  if (SUCCEEDED(com)) CoUninitialize();
  return EXIT_SUCCESS;
}
