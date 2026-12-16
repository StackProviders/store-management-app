#include "window_frame.h"

#include <commctrl.h>
#include <dwmapi.h>
#include <flutter/standard_method_codec.h>
#include <flutter_windows.h>
#include <shellapi.h>
#include <windowsx.h>

#include <algorithm>

namespace {

#ifndef DWMWA_USE_IMMERSIVE_DARK_MODE
#define DWMWA_USE_IMMERSIVE_DARK_MODE 20
#endif

constexpr const wchar_t kPlacementKey[] = L"Software\\StackProvider\\My Store";
constexpr const wchar_t kPlacementValue[] = L"WindowPlacement";

// In the app's own pixels (96 dpi).
constexpr int kFirstWidth = 1360;
constexpr int kFirstHeight = 860;
constexpr int kSmallestWidth = 800;
constexpr int kSmallestHeight = 540;

UINT DpiOf(HWND window) {
  return FlutterDesktopGetDpiForHWND(window);
}

int Scaled(int value, UINT dpi) {
  return MulDiv(value, dpi, 96);
}

// The band along an edge that resizes the window.
int ResizeBorder(HWND window) {
  const UINT dpi = DpiOf(window);
  return GetSystemMetricsForDpi(SM_CYSIZEFRAME, dpi) +
         GetSystemMetricsForDpi(SM_CXPADDEDBORDER, dpi);
}

std::optional<RECT> RectFrom(const flutter::EncodableValue& value) {
  const auto* sides = std::get_if<std::vector<double>>(&value);
  if (!sides || sides->size() != 4) return std::nullopt;
  return RECT{static_cast<LONG>((*sides)[0]), static_cast<LONG>((*sides)[1]),
              static_cast<LONG>((*sides)[2]), static_cast<LONG>((*sides)[3])};
}

}  // namespace

WindowFrame::WindowFrame(HWND window, flutter::BinaryMessenger* messenger)
    : window_(window),
      channel_(
          std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
              messenger, "my_store/window",
              &flutter::StandardMethodCodec::GetInstance())),
      maximized_(IsZoomed(window) != FALSE) {
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    const std::string& method = call.method_name();
    if (method == "attach") {
      result->Success(flutter::EncodableValue(IsZoomed(window_) != FALSE));
      return;
    }
    if (method == "setAreas") {
      drag_areas_.clear();
      maximize_button_ = {0, 0, 0, 0};
      if (const auto* map =
              std::get_if<flutter::EncodableMap>(call.arguments())) {
        const auto drag = map->find(flutter::EncodableValue("drag"));
        if (drag != map->end()) {
          if (const auto* list =
                  std::get_if<flutter::EncodableList>(&drag->second)) {
            for (const auto& entry : *list) {
              if (const auto area = RectFrom(entry)) {
                drag_areas_.push_back(*area);
              }
            }
          }
        }
        const auto maximize = map->find(flutter::EncodableValue("maximize"));
        if (maximize != map->end()) {
          if (const auto area = RectFrom(maximize->second)) {
            maximize_button_ = *area;
          }
        }
      }
      result->Success();
      return;
    }
    if (method == "setDark") {
      const auto* dark = std::get_if<bool>(call.arguments());
      ApplyDark(dark && *dark);
      result->Success();
      return;
    }
    if (method == "minimize") {
      ShowWindow(window_, SW_MINIMIZE);
    } else if (method == "toggleMaximize") {
      ShowWindow(window_, IsZoomed(window_) ? SW_RESTORE : SW_MAXIMIZE);
    } else if (method == "close") {
      PostMessage(window_, WM_CLOSE, 0, 0);
    } else {
      result->NotImplemented();
      return;
    }
    result->Success();
  });
}

WindowFrame::~WindowFrame() {
  if (view_) RemoveWindowSubclass(view_, &WindowFrame::ViewProc, 1);
}

void WindowFrame::AttachView(HWND view) {
  view_ = view;
  SetWindowSubclass(view_, &WindowFrame::ViewProc, 1,
                    reinterpret_cast<DWORD_PTR>(this));

  // A line of frame left at the top keeps the window's shadow.
  const MARGINS margins = {0, 0, 1, 0};
  DwmExtendFrameIntoClientArea(window_, &margins);
  // Has the window measured again, now that HandleMessage answers for it.
  SetWindowPos(window_, nullptr, 0, 0, 0, 0,
               SWP_FRAMECHANGED | SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER |
                   SWP_NOACTIVATE);
}

LRESULT CALLBACK WindowFrame::ViewProc(HWND view, UINT message, WPARAM wparam,
                                       LPARAM lparam, UINT_PTR id,
                                       DWORD_PTR self) {
  if (message == WM_NCHITTEST &&
      reinterpret_cast<WindowFrame*>(self)->HitTest(lparam) != HTCLIENT) {
    return HTTRANSPARENT;
  }
  if (message == WM_NCDESTROY) {
    reinterpret_cast<WindowFrame*>(self)->view_ = nullptr;
    RemoveWindowSubclass(view, &WindowFrame::ViewProc, id);
  }
  return DefSubclassProc(view, message, wparam, lparam);
}

LRESULT WindowFrame::HitTest(LPARAM lparam) const {
  POINT point = {GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
  ScreenToClient(window_, &point);
  if (PtInRect(&maximize_button_, point)) return HTMAXBUTTON;
  if (!IsZoomed(window_) && point.y >= 0 && point.y < ResizeBorder(window_)) {
    RECT client;
    GetClientRect(window_, &client);
    const int corner = ResizeBorder(window_) * 2;
    if (point.x < corner) return HTTOPLEFT;
    if (point.x >= client.right - corner) return HTTOPRIGHT;
    return HTTOP;
  }
  for (const RECT& area : drag_areas_) {
    if (PtInRect(&area, point)) return HTCAPTION;
  }
  return HTCLIENT;
}

std::optional<LRESULT> WindowFrame::HandleMessage(UINT message, WPARAM wparam,
                                                  LPARAM lparam) {
  switch (message) {
    case WM_NCCALCSIZE: {
      if (!wparam) return std::nullopt;
      auto* params = reinterpret_cast<NCCALCSIZE_PARAMS*>(lparam);
      const LONG top = params->rgrc[0].top;
      // Windows' own sides and bottom, for resizing; its bar goes.
      const LRESULT result =
          DefWindowProc(window_, message, wparam, lparam);
      if (result != 0) return result;
      params->rgrc[0].top = top;
      if (IsZoomed(window_)) {
        // A maximized window reaches past the screen by its border.
        params->rgrc[0].top += ResizeBorder(window_);
        // A taskbar that hides itself comes back only to a mouse on the
        // screen's last line, which the window must leave free.
        APPBARDATA taskbar = {sizeof(taskbar)};
        if (SHAppBarMessage(ABM_GETSTATE, &taskbar) & ABS_AUTOHIDE) {
          params->rgrc[0].bottom -= 2;
        }
      }
      return 0;
    }

    case WM_NCHITTEST: {
      const LRESULT edge = DefWindowProc(window_, message, wparam, lparam);
      if (edge != HTCLIENT) return edge;
      return HitTest(lparam);
    }

    // The maximize button is Windows' to find (the snap menu) and ours to
    // draw and press.
    case WM_NCMOUSEMOVE: {
      SetMaximizeHover(wparam == HTMAXBUTTON);
      TRACKMOUSEEVENT track = {sizeof(track), TME_LEAVE | TME_NONCLIENT,
                               window_, 0};
      TrackMouseEvent(&track);
      return std::nullopt;
    }
    case WM_NCMOUSELEAVE:
      SetMaximizeHover(false);
      return std::nullopt;
    case WM_NCLBUTTONDOWN:
    case WM_NCLBUTTONDBLCLK:
      if (wparam == HTMAXBUTTON) return 0;
      return std::nullopt;
    case WM_NCLBUTTONUP:
      if (wparam == HTMAXBUTTON) {
        SetMaximizeHover(false);
        ShowWindow(window_, IsZoomed(window_) ? SW_RESTORE : SW_MAXIMIZE);
        return 0;
      }
      return std::nullopt;

    case WM_GETMINMAXINFO: {
      const UINT dpi = DpiOf(window_);
      auto* info = reinterpret_cast<MINMAXINFO*>(lparam);
      info->ptMinTrackSize.x = Scaled(kSmallestWidth, dpi);
      info->ptMinTrackSize.y = Scaled(kSmallestHeight, dpi);
      return 0;
    }

    case WM_SIZE:
      if (wparam != SIZE_MINIMIZED) {
        const bool maximized = wparam == SIZE_MAXIMIZED;
        if (maximized != maximized_) {
          maximized_ = maximized;
          Notify("maximized", maximized);
        }
      }
      return std::nullopt;

    // The app's light or dark, not Windows', which changes with its colours.
    case WM_DWMCOLORIZATIONCOLORCHANGED:
      if (!dark_) return std::nullopt;
      ApplyDark(*dark_);
      return 0;

    case WM_CLOSE:
    case WM_ENDSESSION:
      SavePlacement();
      return std::nullopt;
  }
  return std::nullopt;
}

void WindowFrame::ApplyDark(bool dark) {
  dark_ = dark;
  const BOOL value = dark;
  DwmSetWindowAttribute(window_, DWMWA_USE_IMMERSIVE_DARK_MODE, &value,
                        sizeof(value));
}

void WindowFrame::SetMaximizeHover(bool hover) {
  if (hover == maximize_hover_) return;
  maximize_hover_ = hover;
  Notify("maximizeHover", hover);
}

void WindowFrame::Notify(const char* method, bool value) {
  channel_->InvokeMethod(method,
                         std::make_unique<flutter::EncodableValue>(value));
}

void WindowFrame::SavePlacement() const {
  WINDOWPLACEMENT placement = {};
  placement.length = sizeof(placement);
  if (!GetWindowPlacement(window_, &placement)) return;
  RegSetKeyValue(HKEY_CURRENT_USER, kPlacementKey, kPlacementValue, REG_BINARY,
                 &placement, sizeof(placement));
}

int WindowFrame::RestorePlacement(HWND window) {
  WINDOWPLACEMENT placement = {};
  DWORD size = sizeof(placement);
  const bool saved =
      RegGetValue(HKEY_CURRENT_USER, kPlacementKey, kPlacementValue,
                  RRF_RT_REG_BINARY, nullptr, &placement,
                  &size) == ERROR_SUCCESS &&
      size == sizeof(placement) && placement.length == sizeof(placement);
  // A screen unplugged since then would leave the window out of reach.
  if (saved && MonitorFromRect(&placement.rcNormalPosition,
                               MONITOR_DEFAULTTONULL) != nullptr) {
    const bool maximized =
        placement.showCmd == SW_SHOWMAXIMIZED ||
        (placement.showCmd == SW_SHOWMINIMIZED &&
         (placement.flags & WPF_RESTORETOMAXIMIZED) != 0);
    placement.flags = 0;
    placement.showCmd = SW_HIDE;
    SetWindowPlacement(window, &placement);
    return maximized ? SW_SHOWMAXIMIZED : SW_SHOWNORMAL;
  }

  MONITORINFO monitor = {};
  monitor.cbSize = sizeof(monitor);
  GetMonitorInfo(MonitorFromWindow(window, MONITOR_DEFAULTTOPRIMARY), &monitor);
  const RECT& work = monitor.rcWork;
  const int room_width = work.right - work.left;
  const int room_height = work.bottom - work.top;
  const UINT dpi = DpiOf(window);
  const int width = Scaled(kFirstWidth, dpi);
  const int height = Scaled(kFirstHeight, dpi);
  // A laptop's screen has no room around it worth keeping.
  if (width >= room_width || height >= room_height) return SW_SHOWMAXIMIZED;
  SetWindowPos(window, nullptr, work.left + (room_width - width) / 2,
               work.top + (room_height - height) / 2, width, height,
               SWP_NOZORDER | SWP_NOACTIVATE);
  return SW_SHOWNORMAL;
}
