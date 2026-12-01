{
  config,
  pkgs,
  lib,
  ...
}:

{
  system.stateVersion = config.system.nixos.release;
  networking.hostName = "bespokeos";

  imports = [
    ./desktop.nix
    ./image.nix
    ./selinux.nix
    ./size-reduction.nix
    ./size-reduction-desktop.nix
    ./update.nix
    ./update-package.nix
  ];

  boot.plymouth = {
    enable = true;
    logo = ./plymouth.png;
  };

  services.getty.helpLine = ''
    ██████╗ ███████╗███████╗██████╗  ██████╗ ██╗  ██╗███████╗ ██████╗ ███████╗
    ██╔══██╗██╔════╝██╔════╝██╔══██╗██╔═══██╗██║ ██╔╝██╔════╝██╔═══██╗██╔════╝
    ██████╔╝█████╗  ███████╗██████╔╝██║   ██║█████╔╝ █████╗  ██║   ██║███████╗
    ██╔══██╗██╔══╝  ╚════██║██╔═══╝ ██║   ██║██╔═██╗ ██╔══╝  ██║   ██║╚════██║
    ██████╔╝███████╗███████║██║     ╚██████╔╝██║  ██╗███████╗╚██████╔╝███████║
    ╚═════╝ ╚══════╝╚══════╝╚═╝      ╚═════╝ ╚═╝  ╚═╝╚══════╝ ╚═════╝ ╚══════╝

                   -={ BespokeOS version ${config.system.image.version} }=-
  '';
  services.getty.autologinUser = "root";
  users.users.root.initialPassword = "";

  environment.systemPackages = [
    pkgs.parted
  ];

  system.image.version = lib.mkDefault "1";
  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}
