{
  device,
  swapSize,
  user,
}:
let
  volume = mountpoint: {
    inherit mountpoint;
    mountOptions = [
      "compress=zstd:3"
      "noatime"
      "nodiscard"
    ];
  };
in
{
  disk.system = {
    inherit device;
    type = "disk";
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          priority = 1;
          device = "${device}-part1";
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        root = {
          device = "${device}-part2";
          size = "100%";
          content = {
            type = "luks";
            name = "cryptroot";
            extraFormatArgs = [
              "--type"
              "luks2"
            ];
            settings.allowDiscards = true;
            content = {
              type = "btrfs";
              subvolumes = {
                "@" = volume "/";
                "@home" = volume "/home";
                "@cache" = volume "/home/${user}/.cache";
                "@nix" = volume "/nix";
                "@log" = volume "/var/log";
                "@docker" = volume "/var/lib/docker";
                "@snapshots" = volume "/.snapshots";
                "@swap" = volume "/swap" // {
                  swap.swapfile = {
                    size = swapSize;
                    priority = 10;
                  };
                };
              };
            };
          };
        };
      };
    };
  };
}
