# Project-level configuration.
cmake_minimum_required(VERSION 3.14)
project(store_management_app LANGUAGES CXX)

# The name of the executable created for the application. Change this to change
# the on-disk name of your application.
set(BINARY_NAME "my_store")

# Explicitly opt in to modern CMake behaviors to avoid warnings with recent
# versions of CMake.
cmake_policy(VERSION 3.14...3.25)

# Define build configuration option.
get_property(IS_MULTICONFIG GLOBAL PROPERTY GENERATOR_IS_MULTI_CONFIG)
if(IS_MULTICONFIG)
  set(CMAKE_CONFIGURATION_TYPES "Debug;Profile;Release"
    CACHE STRING "" FORCE)
else()
  if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE "Debug" CACHE
      STRING "Flutter build mode" FORCE)
    set_property(CACHE CMAKE_BUILD_TYPE PROPERTY STRINGS
      "Debug" "Profile" "Release")
  endif()
endif()
# Define settings for the Profile build mode.
set(CMAKE_EXE_LINKER_FLAGS_PROFILE "${CMAKE_EXE_LINKER_FLAGS_RELEASE}")
set(CMAKE_SHARED_LINKER_FLAGS_PROFILE "${CMAKE_SHARED_LINKER_FLAGS_RELEASE}")
set(CMAKE_C_FLAGS_PROFILE "${CMAKE_C_FLAGS_RELEASE}")
set(CMAKE_CXX_FLAGS_PROFILE "${CMAKE_CXX_FLAGS_RELEASE}")

# Use Unicode for all projects.
add_definitions(-DUNICODE -D_UNICODE)

# local_auth_windows still includes <experimental/coroutine>, which Visual
# Studio 2026's STL (MSVC 14.5x) rejects unless this is defined. Remove once
# the plugin moves to C++20 <coroutine>.
add_compile_definitions(_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS)

# Compilation settings that should be applied to most targets.
#
# Be cautious about adding new options here, as plugins use this function by
# default. In most cases, you should add new options to specific targets instead
# of modifying this function.
function(APPLY_STANDARD_SETTINGS TARGET)
  target_compile_features(${TARGET} PUBLIC cxx_std_17)
  target_compile_options(${TARGET} PRIVATE /W4 /WX /wd"4100")
  target_compile_options(${TARGET} PRIVATE /EHsc)
  target_compile_definitions(${TARGET} PRIVATE "_HAS_EXCEPTIONS=0")
  target_compile_definitions(${TARGET} PRIVATE "$<$<CONFIG:Debug>:_DEBUG>")
endfunction()

# Flutter library and tool build rules.
set(FLUTTER_MANAGED_DIR "${CMAKE_CURRENT_SOURCE_DIR}/flutter")
add_subdirectory(${FLUTTER_MANAGED_DIR})

# Application build; see runner/CMakeLists.txt.
add_subdirectory("runner")

# === ONNX Runtime for flutter_onnxruntime ===
# The plugin downloads ONNX Runtime from github.com/microsoft/onnxruntime
# releases, and Microsoft took that repository off GitHub in November 2026:
# every URL there is a 404 and `flutter build windows` stops with "ONNX Runtime
# extraction directory doesn't exist". The same Microsoft-signed CPU build
# ships in the official NuGet package Microsoft.ML.OnnxRuntime, so it comes
# from there instead, laid out where the plugin keeps its own download
# (include/ and lib/ under plugins/flutter_onnxruntime/onnxruntime/
# onnxruntime-win-x64-<version>). The plugin then skips its download and
# bundles onnxruntime.dll next to the exe as before. (It still logs
# "Downloading ONNX Runtime from: https://github.com/..."; that line is printed
# before it checks the folder, and nothing is fetched from there.)
#
# 1.28.0: NuGet's 1.28 line has no 1.28.3 (the plugin's Windows default, a
# GitHub-only patch), and 1.28.0 is what the plugin pins on Android and iOS.
# To move to another version, set both lines from the package's NuGet page
# (sha256sum of the downloaded .nupkg).
set(ONNXRUNTIME_VERSION "1.28.0")
set(ONNXRUNTIME_NUPKG_SHA256 "769d1d3ea8ab6cd69f737c9dd4d4462aa4ad0ccfa106eaf506efc40d7bead5db")
# Never a "system" ONNX Runtime: the plugin would then link it without bundling
# the DLL, and the app would load whatever onnxruntime.dll Windows has.
set(USE_SYSTEM_ONNXRUNTIME OFF CACHE BOOL "Use system-installed ONNX Runtime" FORCE)
set(ONNXRUNTIME_PREBUILT_DIR
  "${CMAKE_BINARY_DIR}/plugins/flutter_onnxruntime/onnxruntime/onnxruntime-win-x64-${ONNXRUNTIME_VERSION}")
if(NOT EXISTS "${ONNXRUNTIME_PREBUILT_DIR}/include/onnxruntime_cxx_api.h"
   OR NOT EXISTS "${ONNXRUNTIME_PREBUILT_DIR}/lib/onnxruntime.dll")
  set(_ort_url "https://api.nuget.org/v3-flatcontainer/microsoft.ml.onnxruntime/${ONNXRUNTIME_VERSION}/microsoft.ml.onnxruntime.${ONNXRUNTIME_VERSION}.nupkg")
  set(_ort_work "${CMAKE_BINARY_DIR}/onnxruntime-nuget")
  file(REMOVE_RECURSE "${_ort_work}")
  message(STATUS "Downloading ONNX Runtime ${ONNXRUNTIME_VERSION} from ${_ort_url}")
  file(DOWNLOAD "${_ort_url}" "${_ort_work}/onnxruntime.nupkg"
    EXPECTED_HASH SHA256=${ONNXRUNTIME_NUPKG_SHA256} TLS_VERIFY ON STATUS _ort_status)
  list(GET _ort_status 0 _ort_code)
  if(NOT _ort_code EQUAL 0)
    message(FATAL_ERROR "ONNX Runtime download failed (${_ort_status}): ${_ort_url}")
  endif()
  file(ARCHIVE_EXTRACT INPUT "${_ort_work}/onnxruntime.nupkg" DESTINATION "${_ort_work}/x"
    PATTERNS "build/native/include/*" "runtimes/win-x64/native/*")
  # Assembled beside the target and renamed into place last, so an interrupted
  # build never leaves the include/ the plugin checks without the lib/.
  set(_ort_stage "${_ort_work}/onnxruntime-win-x64-${ONNXRUNTIME_VERSION}")
  file(COPY "${_ort_work}/x/build/native/include" DESTINATION "${_ort_stage}")
  file(COPY "${_ort_work}/x/runtimes/win-x64/native/" DESTINATION "${_ort_stage}/lib")
  if(NOT EXISTS "${_ort_stage}/include/onnxruntime_cxx_api.h" OR NOT EXISTS "${_ort_stage}/lib/onnxruntime.lib")
    message(FATAL_ERROR "Unexpected layout in Microsoft.ML.OnnxRuntime ${ONNXRUNTIME_VERSION}")
  endif()
  get_filename_component(_ort_parent "${ONNXRUNTIME_PREBUILT_DIR}" DIRECTORY)
  file(MAKE_DIRECTORY "${_ort_parent}")
  file(REMOVE_RECURSE "${ONNXRUNTIME_PREBUILT_DIR}")
  file(RENAME "${_ort_stage}" "${ONNXRUNTIME_PREBUILT_DIR}")
  file(REMOVE_RECURSE "${_ort_work}")
endif()



# Generated plugin build rules, which manage building the plugins and adding
# them to the application.
include(flutter/generated_plugins.cmake)


# === Installation ===
# Support files are copied into place next to the executable, so that it can
# run in place. This is done instead of making a separate bundle (as on Linux)
# so that building and running from within Visual Studio will work.
set(BUILD_BUNDLE_DIR "$<TARGET_FILE_DIR:${BINARY_NAME}>")
# Make the "install" step default, as it's required to run.
set(CMAKE_VS_INCLUDE_INSTALL_TO_DEFAULT_BUILD 1)
if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
  set(CMAKE_INSTALL_PREFIX "${BUILD_BUNDLE_DIR}" CACHE PATH "..." FORCE)
endif()

set(INSTALL_BUNDLE_DATA_DIR "${CMAKE_INSTALL_PREFIX}/data")
set(INSTALL_BUNDLE_LIB_DIR "${CMAKE_INSTALL_PREFIX}")

install(TARGETS ${BINARY_NAME} RUNTIME DESTINATION "${CMAKE_INSTALL_PREFIX}"
  COMPONENT Runtime)

install(FILES "${FLUTTER_ICU_DATA_FILE}" DESTINATION "${INSTALL_BUNDLE_DATA_DIR}"
  COMPONENT Runtime)

install(FILES "${FLUTTER_LIBRARY}" DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
  COMPONENT Runtime)

if(PLUGIN_BUNDLED_LIBRARIES)
  install(FILES "${PLUGIN_BUNDLED_LIBRARIES}"
    DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
    COMPONENT Runtime)
endif()

# The Visual C++ runtime, next to the exe in Profile and Release builds. The exe,
# the plugins and onnxruntime.dll load msvcp140.dll, msvcp140_1.dll and
# vcruntime140*.dll, and a PC without the "Microsoft Visual C++ Redistributable"
# has none of them: Windows then refuses to start the app ("MSVCP140_1.dll was
# not found"). The whole set comes from this Visual Studio's own redist folder,
# so it is never older than the compiler that built the binaries (an older
# msvcp140.dll can crash newer code), and Windows loads DLLs from the exe's
# folder before System32. App-local deployment like this is allowed by the
# redistributable's licence. tool/package_windows.ps1 refuses to package a build
# where a binary needs a runtime DLL that is not here.
set(CMAKE_INSTALL_SYSTEM_RUNTIME_LIBS_SKIP TRUE)
include(InstallRequiredSystemLibraries)
if(CMAKE_INSTALL_SYSTEM_RUNTIME_LIBS)
  install(FILES ${CMAKE_INSTALL_SYSTEM_RUNTIME_LIBS}
    DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
    CONFIGURATIONS Profile Release
    COMPONENT Runtime)
else()
  message(WARNING "Visual C++ runtime DLLs not found (MSVC_REDIST_DIR: "
    "'${MSVC_REDIST_DIR}'). Release builds will not start on PCs without the "
    "VC++ Redistributable: add Visual Studio's C++ desktop workload.")
endif()

# Copy the native assets provided by the build.dart from all packages.
set(NATIVE_ASSETS_DIR "${PROJECT_BUILD_DIR}native_assets/windows/")
install(DIRECTORY "${NATIVE_ASSETS_DIR}"
   DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
   COMPONENT Runtime)

# Fully re-copy the assets directory on each build to avoid having stale files
# from a previous install.
set(FLUTTER_ASSET_DIR_NAME "flutter_assets")
install(CODE "
  file(REMOVE_RECURSE \"${INSTALL_BUNDLE_DATA_DIR}/${FLUTTER_ASSET_DIR_NAME}\")
  " COMPONENT Runtime)
install(DIRECTORY "${PROJECT_BUILD_DIR}/${FLUTTER_ASSET_DIR_NAME}"
  DESTINATION "${INSTALL_BUNDLE_DATA_DIR}" COMPONENT Runtime)

# Install the AOT library on non-Debug builds only.
install(FILES "${AOT_LIBRARY}" DESTINATION "${INSTALL_BUNDLE_DATA_DIR}"
  CONFIGURATIONS Profile;Release
  COMPONENT Runtime)
