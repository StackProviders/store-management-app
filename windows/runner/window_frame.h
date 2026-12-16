#ifndef RUNNER_WINDOW_FRAME_H_
#define RUNNER_WINDOW_FRAME_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <memory>
#include <optional>
#include <vector>

// The app draws its own window bar (lib/app/desktop_title_bar.dart), so this
// takes Windows' bar away and keeps everything it did: dragging, double-click
// and right-click on the bar, resizing from every edge, the snap menu of
// Windows 11 over the maximize button, and the close, minimize and maximize
// commands. It also remembers the window's place and size, and keeps the
// window from getting smaller than the app can use.
//
// The app tells it over the "my_store/window" channel where on the bar there
// is nothing to press; Windows is told those parts are a caption, which is
// what makes all of the above its own work rather than ours.
class WindowFrame {
 public:
  WindowFrame(HWND window, flutter::BinaryMessenger* messenger);
  ~WindowFrame();

  // Call once the window passes its messages to HandleMessage: this is when
  // Windows' bar goes. |view| is the Flutter view, which covers the whole
  // window and has to let the mouse through where the window should answer.
  void AttachView(HWND view);

  // Answers the messages that are the frame's; nothing for the rest.
  std::optional<LRESULT> HandleMessage(UINT message, WPARAM wparam,
                                       LPARAM lparam);

  // Puts the window where it was last time, or in the middle of the screen.
  // Returns how to show it (normal or maximized).
  static int RestorePlacement(HWND window);

 private:
  static LRESULT CALLBACK ViewProc(HWND view, UINT message, WPARAM wparam,
                                   LPARAM lparam, UINT_PTR id, DWORD_PTR self);

  // HTTOP, HTMAXBUTTON, HTCAPTION… for a point on the screen, HTCLIENT when
  // the page answers.
  LRESULT HitTest(LPARAM lparam) const;
  void SavePlacement() const;
  void ApplyDark(bool dark);
  void SetMaximizeHover(bool hover);
  void Notify(const char* method, bool value);

  HWND window_;
  HWND view_ = nullptr;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;

  // Physical pixels, from the window's top left.
  std::vector<RECT> drag_areas_;
  RECT maximize_button_ = {0, 0, 0, 0};
  bool maximize_hover_ = false;
  bool maximized_ = false;

  // The app's theme, once it has said.
  std::optional<bool> dark_;
};

#endif  // RUNNER_WINDOW_FRAME_H_
