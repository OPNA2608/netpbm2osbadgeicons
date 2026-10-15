{
  lib,
  stdenv,
  runCommand,
  cmake,
  ctestCheckHook,
  gcovr,
  netpbm,
  valgrind,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "netpbm2osbadgeicons";
  version = lib.strings.trim (lib.strings.readFile ./version);

  src =
    let
      srcs = [
        "tests"
        "CMakeLists.txt"
        "version"
        "netpbm2osbadgeicons.c"
        "netpbm2osbadgeicons.h"
      ];
    in
    runCommand "netpbm2osbadgeicons-src" { } (
      ''
        mkdir $out
      ''
      + (lib.strings.concatMapStringsSep "\n" (
        filename: "ln -vs ${./. + "/${filename}"} $out/${filename}"
      ) srcs)
    );

  outputs = [ "out" ] ++ lib.optionals finalAttrs.doCheck [ "coverage" ];

  strictDeps = true;

  nativeBuildInputs = [
    cmake
  ];

  buildInputs = [
    netpbm
  ];

  nativeCheckInputs = [
    ctestCheckHook
    gcovr
    valgrind
  ];

  cmakeFlags = [
    (lib.strings.cmakeBool "NETPBM2OSBADGEICONS_WERROR" true)
    (lib.strings.cmakeBool "NETPBM2OSBADGEICONS_TEST_VALGRIND" true)
  ];

  postConfigure =
    let
      coverageFlags = [
        (lib.strings.cmakeFeature "CMAKE_BUILD_TYPE" "Coverage")
        (lib.strings.cmakeFeature "CMAKE_INSTALL_PREFIX" "/homeless-shelter")
        (lib.strings.cmakeFeature "CMAKE_CTEST_ARGUMENTS" "--output-on-failure")
      ];
      cmakeCoverageConfigureArgs = "-B ../build-coverage ${
        toString (coverageFlags ++ (finalAttrs.cmakeFlags or [ ]))
      } ..";
    in
    lib.optionalString finalAttrs.finalPackage.doCheck ''
      echo Coverage configure
      echo cmake ${cmakeCoverageConfigureArgs}
      cmake ${cmakeCoverageConfigureArgs}
    '';

  postBuild =
    let
      cmakeCoverageBuildArgs = "--build ../build-coverage \${enableParallelBuilding:+-j$NIX_BUILD_CORES} --verbose";
    in
    lib.optionalString finalAttrs.finalPackage.doCheck ''
      echo Coverage build
      echo cmake ${cmakeCoverageBuildArgs}
      cmake ${cmakeCoverageBuildArgs}
    '';

  doCheck = stdenv.buildPlatform.canExecute stdenv.hostPlatform;

  postCheck =
    let
      makeCoverageCheckArgs = "-C ../build-coverage coverage";
    in
    lib.optionalString finalAttrs.finalPackage.doCheck ''
      echo Coverage check
      echo make ${makeCoverageCheckArgs}
      make ${makeCoverageCheckArgs}
    '';

  postInstall = lib.optionalString finalAttrs.finalPackage.doCheck ''
    install -vDm644 ../build-coverage/coverage.html $coverage/coverage.html
  '';

  # For debugging:
  # cmakeBuildType = "Debug";
  # enableParallelChecking = false;
  # ctestFlags = [ "--verbose" ];
})
