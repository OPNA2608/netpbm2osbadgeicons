cmake_minimum_required (VERSION 3.19) # file (REAL_PATH ...)

file (STRINGS version VERSION_RAW)
string (STRIP "${VERSION_RAW}" VERSION_STRIPPED)
string (REGEX REPLACE "-dev$" "" VERSION "${VERSION_STRIPPED}")

project (netpbm2osbadgeicons
  DESCRIPTION "Convert Netpbm images to OS-BADGE-ICONS information"
  VERSION ${VERSION}
  LANGUAGES C
)

# Set allowed values for CMAKE_BUILD_TYPE
set (ALLOWED_BUILD_TYPES "Debug;RelWithDebInfo;Release")
set (CMAKE_BUILD_TYPE "${CMAKE_BUILD_TYPE}" CACHE STRING "${ALLOWED_BUILD_TYPES}" FORCE)
set_property (CACHE CMAKE_BUILD_TYPE PROPERTY STRINGS "${ALLOWED_BUILD_TYPES}")

# Check CMAKE_BUILD_TYPE
string (TOUPPER "${ALLOWED_BUILD_TYPES}" ALLOWED_BUILD_TYPES_UPPER)
string (TOUPPER "${CMAKE_BUILD_TYPE}" CMAKE_BUILD_TYPE_UPPER)
string (FIND "${ALLOWED_BUILD_TYPES_UPPER}" "${CMAKE_BUILD_TYPE_UPPER}" BUILDTYPE_POS_IN_ALLOWLIST)
if (BUILDTYPE_POS_IN_ALLOWLIST LESS 0)
  message (FATAL_ERROR "CMAKE_BUILD_TYPE ${CMAKE_BUILD_TYPE} not in list of allowed types: ${ALLOWED_BUILD_TYPES}")
endif()

# Underdocumented: Different generators name their 'test' target differently (with 'test' being Makefile-specific)
# This asks CMake to make a target that calls ctest.
# https://gitlab.kitware.com/cmake/cmake/-/merge_requests/7615
set (CTEST_TEST_TARGET_ALIAS "check")

include (CTest)

option (NETPBM2OSBADGEICONS_COVERAGE
  "Generate coverage reports (needs Debug build & tests)"
  OFF
)

option (NETPBM2OSBADGEICONS_COVERAGE_HTML
  "Generate single-page HTML coverage report (needs gcovr >=8.0 for --html-single-page)"
  ON
)

if (NETPBM2OSBADGEICONS_COVERAGE)
  if (NOT CMAKE_BUILD_TYPE_UPPER STREQUAL DEBUG)
    message (
      FATAL_ERROR
      "NETPBM2OSBADGEICONS_COVERAGE needs a Debug build. CMAKE_BUILD_TYPE is currently set to: ${CMAKE_BUILD_TYPE}"
    )
  endif()

  if (NOT BUILD_TESTING)
    message (
      FATAL_ERROR
      "NETPBM2OSBADGEICONS_COVERAGE needs BUILD_TESTING to be enabled. Current value is: ${BUILD_TESTING}"
    )
  endif()

  if (NOT CMAKE_C_COMPILER_ID STREQUAL "GNU")
    message (
      FATAL_ERROR
      "Coverage reporting is currently only available with GCC (gcov). Detected compiler ID is: ${CMAKE_C_COMPILER_ID}"
    )
  endif()

  message (STATUS "NETPBM2OSBADGEICONS_COVERAGE is ON, looking for gcovr...")
  find_program (GCOVR_BIN gcovr REQUIRED)
  message (STATUS "gcovr: ${GCOVR_BIN}")

  if (NETPBM2OSBADGEICONS_COVERAGE_HTML)
    message (STATUS "NETPBM2OSBADGEICONS_COVERAGE_HTML is ON, checking if gcovr understands --html-single-page...")
    execute_process (
      COMMAND ${GCOVR_BIN} --html --html-details --html-single-page --output ${CMAKE_BINARY_DIR}/gcovr-html-test
      RESULT_VARIABLE GCOVR_HTML_TEST
    )
    if (NOT GCOVR_HTML_TEST EQUAL 0)
      message (
        FATAL_ERROR
        "${GCOVR_BIN} does not understand --html-single-page, NETPBM2OSBADGEICONS_COVERAGE_HTML is not possible."
      )
    endif()
  endif()
endif()

set (CMAKE_C_STANDARD 99)
set (CMAKE_C_EXTENSIONS OFF)
set (CMAKE_C_STANDARD_REQUIRED ON)

include (GNUInstallDirs)

set (PRIVATE_COMPILE_OPTIONS)
set (PRIVATE_LINK_OPTIONS)

if (MSVC)
  list (APPEND PRIVATE_COMPILE_OPTIONS "/W4")
else()
  list (APPEND PRIVATE_COMPILE_OPTIONS
    "-Wall"
    "-Wextra"
    "-pedantic"
  )
endif()

if (NETPBM2OSBADGEICONS_COVERAGE)
  list (APPEND PRIVATE_COMPILE_OPTIONS "--coverage")
  list (APPEND PRIVATE_LINK_OPTIONS "--coverage")
endif()

option (NETPBM2OSBADGEICONS_WERROR "Treat warnings as errors" OFF)
if (NETPBM2OSBADGEICONS_WERROR)
  if (CMAKE_VERSION VERSION_GREATER_EQUAL 3.24)
    set (CMAKE_COMPILE_WARNING_AS_ERROR ON)
  elseif (MSVC)
    list (APPEND PRIVATE_COMPILE_OPTIONS "/WX")
  else()
    list (APPEND PRIVATE_COMPILE_OPTIONS "-Werror")
  endif()

  # don't care about *_s functions on MSVC
  if (MSVC)
    list (APPEND PRIVATE_COMPILE_OPTIONS "/D_CRT_SECURE_NO_WARNINGS")
  endif()
endif()

# TODO: Check if function available even when libm not found / unavailable
find_library (LIBM m) # round()

find_path (NETPBM_INCLUDE_DIR netpbm/pam.h)
message (STATUS "netpbm include dir: ${NETPBM_INCLUDE_DIR}")
find_library (NETPBM_LIB netpbm)
message (STATUS "netpbm library: ${NETPBM_LIB}")
if (NOT NETPBM_INCLUDE_DIR OR NOT NETPBM_LIB)
  message (FATAL_ERROR "Failed to determine NETPBM_INCLUDE_DIR or NETPBM_LIB")
endif()

add_executable ("${PROJECT_NAME}" netpbm2osbadgeicons.c)

target_compile_options ("${PROJECT_NAME}"
  PRIVATE "${PRIVATE_COMPILE_OPTIONS}"
)

target_include_directories ("${PROJECT_NAME}"
  PRIVATE "${NETPBM_INCLUDE_DIR}"
)

target_link_options ("${PROJECT_NAME}"
  PRIVATE "${PRIVATE_LINK_OPTIONS}"
)

target_link_libraries ("${PROJECT_NAME}"
  PRIVATE "${NETPBM_LIB}"
)

if (LIBM)
  target_link_libraries ("${PROJECT_NAME}"
    PRIVATE "${LIBM}"
  )
endif()

install (TARGETS "${PROJECT_NAME}"
  RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}"
)

if (BUILD_TESTING)
  set (NETPBM2OSBADGEICONS_TEST_VALGRIND_DEFAULT OFF)
  if (CMAKE_SYSTEM_NAME STREQUAL "Linux")
    set (NETPBM2OSBADGEICONS_TEST_VALGRIND_DEFAULT ON)
  endif()
  option (
    NETPBM2OSBADGEICONS_TEST_VALGRIND
    "Verify with Valgrind that code is leak-free"
    ${NETPBM2OSBADGEICONS_TEST_VALGRIND_DEFAULT}
  )

  if (NETPBM2OSBADGEICONS_TEST_VALGRIND)
    message (STATUS "NETPBM2OSBADGEICONS_TEST_VALGRIND is ON, looking for valgrind...")
    find_program (VALGRIND_BIN valgrind REQUIRED)
    message (STATUS "valgrind: ${VALGRIND_BIN}")
  endif()

  add_subdirectory (tests)
endif()

if (NETPBM2OSBADGEICONS_COVERAGE)
  # Newer CMake adds CMAKE_SKIP_TEST_ALL_DEPENDENCY for controlling whether the generator-specific target should depend
  # on 'all'. The generator-agnostic CTEST_TEST_TARGET_ALIAS doesn't have this yet.
  add_dependencies (check "${PROJECT_NAME}")
  if (NETPBM2OSBADGEICONS_TEST_VALGRIND)
    add_dependencies (check valgrind-checker)
  endif()

  add_custom_target (coverage)

  add_custom_command (
    OUTPUT ${CMAKE_BINARY_DIR}/coverage.txt
    COMMAND
      ${GCOVR_BIN}
      --root ${CMAKE_SOURCE_DIR}
      --output ${CMAKE_BINARY_DIR}/coverage.txt
    COMMENT "Generating coverage.txt"
    DEPENDS
      "${PROJECT_NAME}" # otherwise file changes don't actually cause the report to get regenerated :(
      check
    VERBATIM
  )
  add_custom_target (coverage_txt DEPENDS ${CMAKE_BINARY_DIR}/coverage.txt)
  add_dependencies(coverage coverage_txt)

  if (NETPBM2OSBADGEICONS_COVERAGE_HTML)
    add_custom_command (
      OUTPUT ${CMAKE_BINARY_DIR}/coverage.html
      COMMAND
        ${GCOVR_BIN}
        --html --html-details --html-single-page
        --root ${CMAKE_SOURCE_DIR}
        --output ${CMAKE_BINARY_DIR}/coverage.html
      COMMENT "Generating coverage.html"
      DEPENDS
        "${PROJECT_NAME}" # otherwise file changes don't actually cause the report to get regenerated :(
        check
      VERBATIM
    )
    add_custom_target (coverage_html DEPENDS ${CMAKE_BINARY_DIR}/coverage.html)
    add_dependencies(coverage coverage_html)
  endif()

  message (NOTICE "!!! To get coverage information, build the 'coverage' target")
  message (NOTICE "!!! coverage information should then be found in:")
  message (NOTICE "!!! - ${CMAKE_BINARY_DIR}/coverage.txt")
  if (NETPBM2OSBADGEICONS_COVERAGE_HTML)
    message (NOTICE "!!! - ${CMAKE_BINARY_DIR}/coverage.html")
  endif()
endif()
