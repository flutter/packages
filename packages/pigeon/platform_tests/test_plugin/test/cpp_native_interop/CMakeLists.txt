# Copyright 2013 The Flutter Authors
# Use of this source code is governed by a BSD-style license that can be
# found in the LICENSE file.

cmake_minimum_required(VERSION 3.16)
project(pigeon_cpp_native_interop LANGUAGES C CXX)

find_package(Threads REQUIRED)
add_library(pigeon_cpp_objects OBJECT
  "${PIGEON_GENERATED_DIR}/messages.cpp"
  "${PIGEON_GENERATED_DIR}/sync_messages.cpp"
  fixture.cpp
  abi_header_test.c
  "${FLUTTER_CPP_WRAPPER_DIR}/standard_codec.cc"
)
target_include_directories(pigeon_cpp_objects PUBLIC
  "${PIGEON_GENERATED_DIR}"
  "${FLUTTER_CPP_WRAPPER_DIR}/include"
)
target_compile_features(pigeon_cpp_objects PUBLIC cxx_std_17)
set_target_properties(pigeon_cpp_objects PROPERTIES POSITION_INDEPENDENT_CODE ON)
add_library(pigeon_cpp_test SHARED)
target_link_libraries(pigeon_cpp_test PRIVATE pigeon_cpp_objects Threads::Threads)
if(WIN32)
  set_target_properties(pigeon_cpp_test PROPERTIES PREFIX "")
endif()
if(MSVC)
  target_compile_options(pigeon_cpp_objects PRIVATE /EHsc)
endif()

add_executable(pigeon_cpp_native_test native_test.cpp)
target_link_libraries(pigeon_cpp_native_test PRIVATE pigeon_cpp_objects Threads::Threads)
foreach(target pigeon_cpp_test pigeon_cpp_native_test)
  set_target_properties(${target} PROPERTIES
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin"
    LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin"
    RUNTIME_OUTPUT_DIRECTORY_DEBUG "${CMAKE_BINARY_DIR}/bin"
    RUNTIME_OUTPUT_DIRECTORY_RELEASE "${CMAKE_BINARY_DIR}/bin"
    LIBRARY_OUTPUT_DIRECTORY_DEBUG "${CMAKE_BINARY_DIR}/bin"
    LIBRARY_OUTPUT_DIRECTORY_RELEASE "${CMAKE_BINARY_DIR}/bin"
  )
endforeach()
enable_testing()
add_test(NAME native_interop COMMAND pigeon_cpp_native_test)
set_tests_properties(native_interop PROPERTIES TIMEOUT 30)
