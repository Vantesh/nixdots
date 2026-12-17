{ pins, pkgs, ... }:
let
  inherit (pins) goodix;
  projectVersion =
    src:
    builtins.head (
      builtins.match "project\\([^)]*version: '([0-9.]+)'.*" (builtins.readFile "${src}/meson.build")
    );

  libfprint = pkgs.libfprint.overrideAttrs (old: {
    version = projectVersion pins.libfprint;
    src = pins.libfprint;
    patches = [
      "${goodix}/patches/libfprint/libfprint-update-result.patch"
      "${goodix}/patches/libfprint/libfprint-goodix53x5-usb-persist.patch"
      "${goodix}/patches/libfprint/libfprint-idle-suspend-notify.patch"
      "${goodix}/meson-integration.patch"
    ];
    postPatch = ''
      cp -r ${goodix}/drivers/goodix53x5 libfprint/drivers/
      cp -r ${goodix}/tests/{test-goodix53x5-milan-*,native-match,native-preprocess,native-study} tests/
      patchShebangs tests
    '';
    buildInputs = old.buildInputs ++ [ pkgs.libdeflate ];
    mesonFlags = [
      "-Ddrivers=goodix53x5"
      "-Dudev_hwdb=disabled"
      "-Dudev_rules=disabled"
      "-Dinstalled-tests=false"
    ];
    installCheckPhase = ''
      runHook preInstallCheck
      meson test --no-rebuild --print-errorlogs \
        fpi-device goodix53x5-milan-synthetic goodix53x5-milan-state \
        goodix53x5-milan-runtime goodix53x5-milan-transport
      runHook postInstallCheck
    '';
    postInstall = ''
      install -Dm644 ${goodix}/udev/99-goodix53x5-milan-persist.rules \
        "$out/lib/udev/rules.d/99-goodix53x5-milan-persist.rules"
    '';
  });

  fprintd = (pkgs.fprintd.override { inherit libfprint; }).overrideAttrs (old: rec {
    version = projectVersion pins.fprintd;
    src = pins.fprintd;
    patches = old.patches ++ [
      "${goodix}/patches/fprintd/${version}-milan-update-save.patch"
      "${goodix}/patches/fprintd/${version}-serviced-session.patch"
    ];
  });
in
{
  services.fprintd = {
    enable = true;
    # The lock screen uses D-Bus for fingerprint authentication.
    enablePam = false;
    package = fprintd;
  };

  services.udev.packages = [ libfprint ];
}
