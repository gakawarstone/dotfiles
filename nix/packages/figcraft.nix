{
  fetchurl,
  lib,
  rustPlatform,
  makeWrapper,
  symlinkJoin,
  glibc,
  mesa,
  libGL,
  libxkbcommon,
  wayland,
  vulkan-loader,
  libx11,
  libxcursor,
  libxi,
  libxrandr,
}:

let
  editor = rustPlatform.buildRustPackage rec {
    pname = "figcraft";
    version = "0.21.0";

    src = fetchurl {
      name = "figcraft-${version}.tar.gz";
      url = "https://codeload.github.com/storytold/figcraft/tar.gz/refs/tags/v${version}";
      hash = "sha256-GoMolWfebshgQm8wINnVcqQhgLZ0SJQCSw3GRmoRJSc=";
    };

    prePatch = ''
      sed -i 's/\r$//' crates/ui-egui/src/canvas.rs
    '';
    patches = [ ./figcraft-mocha.patch ];
    # Nix skips the four unused egui patches listed in Cargo.lock when vendoring.
    postPatch = ''
      sed -Ei '/^egui_(demo_lib|inspection|kittest|system_font_provider) = /d' Cargo.toml
    '';
    cargoHash = "sha256-GGhA2mxvjVB05c9dg1zASZlaEO6rLng1Pc6iLvQibBE=";
    nativeBuildInputs = [ makeWrapper ];
    env.CARGO_PROFILE_RELEASE_LTO = "false";
    env.CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "16";
    cargoBuildFlags = [
      "-p"
      "figcraft"
      "-p"
      "figcraft-cli"
    ];
    cargoTestFlags = [
      "-p"
      "figcraft-ui-egui"
      "--lib"
      "theme::tests::"
    ];

    postInstall = ''
      install -Dm644 packaging/linux/*.desktop -t "$out/share/applications"
      install -Dm644 packaging/linux/*.mime.xml -t "$out/share/mime/packages"
      mkdir -p "$out/share/icons"
      cp -r assets/app-icon/hicolor "$out/share/icons/"
      wrapProgram "$out/bin/figcraft" --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          libGL
          libxkbcommon
          wayland
          vulkan-loader
          libx11
          libxcursor
          libxi
          libxrandr
        ]
      }
    '';

    meta = {
      description = "FigCraft design editor with Catppuccin Mocha dark mode";
      homepage = "https://github.com/storytold/figcraft";
      license = with lib.licenses; [
        mit
        asl20
      ];
      mainProgram = "figcraft";
    };
  };
in
symlinkJoin {
  inherit (editor) name meta;
  paths = [ editor ];
  nativeBuildInputs = [ makeWrapper ];
  postBuild = ''
    # Arch has no /run/opengl-driver. Keep Nix libc first when loading the host NVIDIA driver.
    wrapProgram "$out/bin/figcraft" --run '
      if [[ -f /etc/arch-release ]]; then
        export __EGL_VENDOR_LIBRARY_DIRS=${mesa}/share/glvnd/egl_vendor.d
        if [[ -f /usr/share/vulkan/icd.d/nvidia_icd.json ]]; then
          export VK_DRIVER_FILES=/usr/share/vulkan/icd.d/nvidia_icd.json
          export LD_LIBRARY_PATH="${glibc}/lib:/usr/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
        fi
      fi'
  '';
}
