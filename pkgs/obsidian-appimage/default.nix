# Obsidian from upstream's AppImage, on the Electron it ships with.
#
# nixpkgs' obsidian runs Obsidian's prebuilt asar on whatever Electron
# nixpkgs has, which Obsidian never tested against. Unstable's Electron bumps
# broke it twice in a week (43: blank window; 45: half-styled vault,
# "reading 'origin'" in the app:// filter). The AppImage carries the Electron
# Obsidian ships (1.15.1 → Electron 43.8.9), so a nixpkgs bump can't reach it.
#
# Update: bump `version`, then `nix store prefetch-file` the new AppImage URL
# for `hash` (latest: obsidianmd/obsidian-releases desktop-releases.json).
{
  lib,
  appimageTools,
  fetchurl,
  makeWrapper,
}:
let
  pname = "obsidian";
  version = "1.15.1";
  src = fetchurl {
    url = "https://github.com/obsidianmd/obsidian-releases/releases/download/v${version}/Obsidian-${version}.AppImage";
    hash = "sha256-UV/0m7Jj0IhBBprcRgAtrpRWLlBB+3dis6Hct74QpRo=";
  };
  extracted = appimageTools.extract { inherit pname version src; };
in
appimageTools.wrapType2 {
  inherit pname version src;

  # Wayland + text-input-v3 IME flags, gated like nixpkgs' wrapper
  # (NIXOS_OZONE_WL is set session-wide in productivity.nix). The desktop
  # entry keeps nixpkgs' `obsidian.desktop` ID so MIME defaults and the
  # obsidian:// handler carry over.
  extraInstallCommands = ''
    source "${makeWrapper}/nix-support/setup-hook"
    wrapProgram $out/bin/obsidian \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform=wayland --enable-wayland-ime=true --wayland-text-input-version=3}}"

    install -Dm444 ${extracted}/md.obsidian.Obsidian.desktop $out/share/applications/obsidian.desktop
    substituteInPlace $out/share/applications/obsidian.desktop \
      --replace-fail 'Exec=AppRun --no-sandbox %U' 'Exec=obsidian %U'
    cp -r ${extracted}/usr/share/icons $out/share/
  '';

  meta = {
    description = "Knowledge base on local Markdown files (upstream AppImage)";
    homepage = "https://obsidian.md";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "obsidian";
  };
}
