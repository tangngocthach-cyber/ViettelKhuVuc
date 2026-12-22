# Imported after the generated plugin targets. Keep Flutter and plugin
# compile options intact. The desktop shell needs the comctl32 subclass API.
target_link_libraries(${BINARY_NAME} PRIVATE comctl32 shell32)
if(MSVC AND TARGET webview_windows_plugin)
  target_compile_definitions(webview_windows_plugin PRIVATE
      _SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS)
endif()
