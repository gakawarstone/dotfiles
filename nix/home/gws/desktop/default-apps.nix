{
  config,
  lib,
  pkgs,
  ...
}:
let
  pc = config.dotfiles.defaultApps.profile == "pc";
  browser = if pc then "zen-browser.desktop" else "helium.desktop";
  telegram = lib.getExe' pkgs.telegram-desktop "Telegram";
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
      "image/svg+xml"
      "x-scheme-handler/http"
      "x-scheme-handler/https"
      "x-scheme-handler/about"
      "x-scheme-handler/unknown"
    ]
    // forTypes "dotfiles-telegram.desktop" telegramTypes
    // forTypes "io.github.billsecond.mailcraft.desktop" mailTypes
    // forTypes "dotfiles-thunderbird.desktop" messageLinkTypes
    // forTypes "dotfiles-nvim.desktop" [ "text/plain" ]
    // forTypes "com.github.neithern.g4music.desktop" [
      "audio/mpeg"
      "audio/flac"
      "audio/ogg"
      "audio/x-vorbis+ogg"
      "audio/x-opus+ogg"
      "audio/mp4"
      "audio/x-m4a"
      "audio/wav"
      "audio/x-wav"
      "audio/vnd.wave"
    ]
    // forTypes "mpv.desktop" [
      "video/mp4"
      "video/x-matroska"
      "video/webm"
      "video/x-msvideo"
      "video/quicktime"
      "video/x-ms-wmv"
    ];
  pcDefaults =
    forTypes browser [
      "x-scheme-handler/chrome"
      "application/x-extension-htm"
      "application/x-extension-html"
      "application/x-extension-shtml"
      "application/x-extension-xhtml"
      "application/x-extension-xht"
    ]
    // forTypes "PortProton.desktop" [
      "application/vnd.microsoft.portable-executable"
      "application/x-ms-dos-executable"
      "application/x-wine-extension-msp"
      "application/x-msi"
      "application/x-msdos-program"
      "text/win-bat"
    ]
    // forTypes "ai.storyteller.photocraft.desktop" [
      "image/jpeg"
      "image/png"
      "image/tiff"
      "image/bmp"
      "image/gif"
      "image/webp"
      "image/avif"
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
    ]
    // {
      "application/pdf" = "okularApplication_pdf.desktop";
      "inode/directory" = "foot-directory.desktop";
      "x-scheme-handler/discord" = "legcord.desktop";
      "x-scheme-handler/jetbrains" = "jetbrainsd.desktop";
      "x-scheme-handler/t3code" = "com.t3tools.T3Code.desktop";
      "x-scheme-handler/codex" = "chatgpt-web.desktop";
    };
  laptopDefaults = {
    "application/pdf" = "org.pwmt.zathura.desktop";
    "image/jpeg" = "feh.desktop";
    "image/png" = "feh.desktop";
  };
  defaults = shared // (if pc then pcDefaults else laptopDefaults);
in
{
  options.dotfiles.defaultApps.profile = lib.mkOption {
    type = lib.types.enum [
      "pc"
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
        // lib.optionalAttrs pc {
          "x-scheme-handler/t3code" = [
            defaults."x-scheme-handler/t3code"
            "t3code.desktop"
          ];
        };
    };

    # The PC already has an unmanaged legacy list. Leave it untouched.
    xdg.dataFile."applications/mimeapps.list".enable = !pc;
    dotfiles.protectedFiles = lib.optional pc ".config/mimeapps.list";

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
      dotfiles-nvim = {
        name = "Neovim";
        exec = "foot -e nvim %F";
        mimeType = [ "text/plain" ];
        noDisplay = true;
      };
    };
  };
}
