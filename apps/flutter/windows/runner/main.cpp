#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <shlobj.h>
#include <windows.h>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <string>

#include "flutter_window.h"
#include "utils.h"

#pragma comment(lib, "shell32.lib")
#pragma comment(lib, "ole32.lib")

namespace {

// Written by the Dart side (lib/utils/desktop_window.dart) into the
// path_provider support directory, which derives from Runner.rc's
// CompanyName and ProductName: "<width> <height> <maximized> <rrggbb>".
// Sizes are logical pixels. Reading it here lets the window open at its final
// place and colour before the engine starts.
struct StartupState {
  double width = 0;
  double height = 0;
  bool maximized = false;
  bool has_background = false;
  COLORREF background = 0;
};

StartupState ReadStartupState() {
  StartupState state;
  PWSTR roaming = nullptr;
  if (FAILED(SHGetKnownFolderPath(FOLDERID_RoamingAppData, 0, nullptr,
                                  &roaming))) {
    return state;
  }
  std::wstring path =
      std::wstring(roaming) + L"\\bggRGjQaUbCoE\\c001apk\\window_state";
  CoTaskMemFree(roaming);
  FILE* file = nullptr;
  if (_wfopen_s(&file, path.c_str(), L"r") != 0 || file == nullptr) {
    return state;
  }
  double width = 0, height = 0;
  int maximized = 0;
  unsigned int rgb = 0;
  int fields = fscanf_s(file, "%lf %lf %d %x", &width, &height, &maximized,
                        &rgb);
  fclose(file);
  if (fields >= 3 && std::isfinite(width) && std::isfinite(height)) {
    state.width = width;
    state.height = height;
    state.maximized = maximized != 0;
  }
  if (fields == 4) {
    state.has_background = true;
    state.background = RGB((rgb >> 16) & 0xff, (rgb >> 8) & 0xff, rgb & 0xff);
  }
  return state;
}

bool SystemUsesDarkTheme() {
  DWORD light = 1;
  DWORD size = sizeof(light);
  RegGetValue(HKEY_CURRENT_USER,
              L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize",
              L"AppsUseLightTheme", RRF_RT_REG_DWORD, nullptr, &light, &size);
  return light == 0;
}

// Mirrors desktopStartupBounds() in lib/utils/desktop_window.dart: three
// feed columns (1280x720) or the remembered size, shrunk to the primary
// display's work area and centred on it.
RECT StartupBounds(const StartupState& state) {
  HMONITOR monitor = MonitorFromPoint({0, 0}, MONITOR_DEFAULTTOPRIMARY);
  MONITORINFO info = {sizeof(MONITORINFO)};
  GetMonitorInfo(monitor, &info);
  const RECT work = info.rcWork;
  const double scale = FlutterDesktopGetDpiForMonitor(monitor) / 96.0;
  const double max_width =
      std::max(1.0, (work.right - work.left) / scale - 32);
  const double max_height =
      std::max(1.0, (work.bottom - work.top) / scale - 32);
  double width, height;
  if (state.width >= 200 && state.height >= 200) {
    width = std::min(state.width, max_width);
    height = std::min(state.height, max_height);
  } else {
    const double fit =
        std::min(1.0, std::min(max_width / 1280, max_height / 720));
    width = 1280 * fit;
    height = 720 * fit;
  }
  const LONG physical_width = static_cast<LONG>(std::lround(width * scale));
  const LONG physical_height = static_cast<LONG>(std::lround(height * scale));
  const LONG left =
      work.left + (work.right - work.left - physical_width) / 2;
  const LONG top = work.top + (work.bottom - work.top - physical_height) / 2;
  return {left, top, left + physical_width, top + physical_height};
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");
  // Impeller's OpenGL ES backend compiles its whole pipeline set through
  // ANGLE and the D3D shader compiler before the first frame (~0.65 s, no
  // lazy mode on Windows). Skia starts in a fraction of that. Its only cost
  // here is that liquid glass falls back to plain frosting on Windows.
  project.set_impeller_switch(flutter::ImpellerSwitch::Disabled);

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  const StartupState state = ReadStartupState();
  const COLORREF background =
      state.has_background ? state.background
      : SystemUsesDarkTheme() ? RGB(0x14, 0x12, 0x18)
                              : RGB(0xfe, 0xf7, 0xff);
  if (!window.CreateAndShow(L"c001apk", StartupBounds(state), state.maximized,
                            background)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
