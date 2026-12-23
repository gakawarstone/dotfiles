{
  config,
  lib,
  pkgs,
  ...
}:
let
  arch = config.dotfiles.defaultApps.profile == "arch";
  browser = if arch then "zen.desktop" else "helium.desktop";
  telegram =
    if arch then
      "${config.home.homeDirectory}/.local/opt/Telegram/Telegram"
    else
      lib.getExe' pkgs.telegram-desktop "Telegram";
  telegramTypes = [
    "x-scheme-handler/tg"
    "x-scheme-handler/ton"
    "x-scheme-handler/tonsite"
  ];
  mailTypes = [
    "x-scheme-handler/mailto"
    "message/rfc822"
  ];
  # MailCraft does not open mid: links.
  messageLinkTypes = [ "x-scheme-handler/mid" ];
  forTypes = app: types: lib.genAttrs types (_: app);
  shared =
    forTypes browser [
      "application/xhtml+xml"
      "text/html"
      "x-scheme-handler/http"
      "x-scheme-handler/https"
    ]
    // forTypes "dotfiles-telegram.desktop" telegramTypes
    // forTypes "io.github.billsecond.mailcraft.desktop" mailTypes
    // forTypes "dotfiles-thunderbird.desktop" messageLinkTypes
    // forTypes "mpv.desktop" [
      "video/mp4"
      "video/x-matroska"
      "video/x-msvideo"
      "video/quicktime"
      "video/x-ms-wmv"
    ]
    // forTypes "ai.storyteller.wordcraft.desktop" [
      "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
      "application/vnd.oasis.opendocument.text"
      "application/msword"
    ]
    // forTypes "ai.storyteller.gridcraft.desktop" [
      "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
      "application/vnd.oasis.opendocument.spreadsheet"
    ]
    // forTypes "ai.storyteller.deckcraft.desktop" [
      "application/vnd.openxmlformats-officedocument.presentationml.presentation"
      "application/vnd.ms-powerpoint"
    ];
  archDefaults =
    forTypes browser [
      "x-scheme-handler/chrome"
      "application/x-extension-htm"
      "application/x-extension-html"
      "application/x-extension-shtml"
      "application/x-extension-xhtml"
      "application/x-extension-xht"
    ]
    // forTypes "PortProton.desktop" [
      "application/x-ms-dos-executable"
      "application/x-wine-extension-msp"
      "application/x-msi"
      "application/x-msdos-program"
      "text/win-bat"
    ]
    // forTypes "io.github.ZacharyZhang_NY.OmaPhoto.desktop" [
      "image/jpeg"
      "image/png"
      "image/tiff"
    ]
    // forTypes "ai.storyteller.photocraft.desktop" [
      "image/bmp"
      "image/gif"
      "image/webp"
      "image/avif"
    ]
    // {
      "video/webm" = "firefox.desktop";
      "image/svg+xml" = "firefox.desktop";
      "text/plain" = "nvim.desktop";
      "application/pdf" = "okularApplication_pdf.desktop";
      "inode/directory" = "foot-directory.desktop";
      "x-scheme-handler/about" = "vivaldi-stable.desktop";
      "x-scheme-handler/unknown" = "vivaldi-stable.desktop";
      "x-scheme-handler/discord" = "legcord.desktop";
      "x-scheme-handler/jetbrains" = "jetbrainsd.desktop";
      "x-scheme-handler/t3code" = "com.t3tools.T3Code.desktop";
      "x-scheme-handler/codex" = "chatgpt-web.desktop";
    };
  laptopDefaults = {
    "text/plain" = "dotfiles-nvim.desktop";
    "application/pdf" = "org.pwmt.zathura.desktop";
    "image/jpeg" = "feh.desktop";
    "image/png" = "feh.desktop";
    "video/webm" = "mpv.desktop";
  };
  defaults = shared // (if arch then archDefaults else laptopDefaults);
in
{
  options.dotfiles.defaultApps.profile = lib.mkOption {
    type = lib.types.enum [
      "arch"
      "laptop"
    ];
    description = "Desktop application defaults for this Home Manager profile.";
  };

  config = {
    xdg.mimeApps = {
      enable = true;
      defaultApplications = defaults;
      associations.added =
        defaults
        // lib.optionalAttrs arch {
          "x-scheme-handler/t3code" = [
            defaults."x-scheme-handler/t3code"
            "t3code.desktop"
          ];
        };
    };

    # Arch already has an unmanaged legacy list. Leave it untouched.
    xdg.dataFile."applications/mimeapps.list".enable = !arch;
    dotfiles.protectedFiles = lib.optional arch ".config/mimeapps.list";

    xdg.desktopEntries = {
      dotfiles-telegram = {
        name = "Telegram";
        exec = "${telegram} -- %U";
        mimeType = telegramTypes;
        noDisplay = true;
      };
      dotfiles-thunderbird = {
        name = "Thunderbird";
        exec = "thunderbird %u";
        mimeType = mailTypes ++ messageLinkTypes;
        noDisplay = true;
      };
      dotfiles-nvim = lib.mkIf (!arch) {
        name = "Neovim";
        exec = "foot -e nvim %F";
        mimeType = [ "text/plain" ];
        noDisplay = true;
      };
    };
  };
}
