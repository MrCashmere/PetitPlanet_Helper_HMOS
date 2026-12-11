cmake_minimum_required(VERSION 3.20)
project(StarValleyGlass LANGUAGES CXX)
add_library(entry SHARED napi_init.cpp dock_glass.cpp)
target_compile_features(entry PRIVATE cxx_std_17)
# N-API is the sole module boundary. Keep the static runtime private to this DSO.
set_target_properties(entry PROPERTIES CXX_VISIBILITY_PRESET hidden VISIBILITY_INLINES_HIDDEN YES)
target_compile_options(entry PRIVATE -fno-exceptions -fno-rtti -ffunction-sections -fdata-sections)
target_link_options(entry PRIVATE -Wl,--gc-sections -Wl,--exclude-libs,ALL)
target_link_libraries(entry PRIVATE libace_napi.z.so libnative_window.so libEGL.so libGLESv3.so)
