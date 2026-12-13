{ config, pkgs, ... }:

let
  # tack calls the GitHub API for rev lookups and comparisons. Without a token
  # it only gets 60 requests/hour and GraphQL comparisons fail outright, which
  # makes `tack update` flaky and eventually fail mid-run. Reuse the token `gh`
  # already stores in its keyring unless one is exported explicitly.
  tack = pkgs.writeShellScriptBin "tack" ''
    if [ -z "''${GITHUB_TOKEN:-}" ] && [ -z "''${GH_TOKEN:-}" ]; then
      if command -v gh >/dev/null 2>&1; then
        GH_TOKEN="$(gh auth token 2>/dev/null || true)"
        export GH_TOKEN
      fi
    fi
    exec ${pkgs.tack}/bin/tack "$@"
  '';
in
{
  # Experimental Features
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # Bootloader
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # Filesystems
  boot.supportedFilesystems = [ "btrfs" ];

  # Networking
  networking.nameservers = [ "1.1.1.1" "8.8.8.8" ];
  networking.networkmanager.enable = true;

  # Time and Locale
  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "de_DE.UTF-8";
    LC_IDENTIFICATION = "de_DE.UTF-8";
    LC_MEASUREMENT = "de_DE.UTF-8";
    LC_MONETARY = "de_DE.UTF-8";
    LC_NAME = "de_DE.UTF-8";
    LC_NUMERIC = "de_DE.UTF-8";
    LC_PAPER = "de_DE.UTF-8";
    LC_TELEPHONE = "de_DE.UTF-8";
    LC_TIME = "de_DE.UTF-8";
  };

  # Services
  services.tailscale = {
    enable = true;
    # Required for exit node / subnet router use: enables
    # net.ipv4.conf.all.forwarding and net.ipv6.conf.all.forwarding.
    useRoutingFeatures = "server";
    # Opens UDP 41641 so peers can reach this node directly instead of
    # always relaying through DERP.
    openFirewall = true;
  };
  services.openssh.enable = true;
  services.printing.enable = true;
  services.flatpak.enable = true;

  # XDG Portal
  xdg.portal.enable = true;

  # Security
  security.rtkit.enable = true;
  security.sudo.wheelNeedsPassword = false;

  # GPG Agent
  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = true;
    pinentryPackage = pkgs.pinentry-curses;
  };

  # Programs
  programs.firefox.enable = true;
  programs.zsh.enable = true;
  # Pin management for the flake: `tack look` / `tack update` instead of
  # `nix flake update`. Inputs live in .tack/pins.toml at the repo root.
  programs.tack = {
    enable = true;
    package = tack;
  };
  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = [ pkgs.gcc ];

  # User configuration
  users.users.taimoor = {
    isNormalUser = true;
    description = "taimoor";
    shell = pkgs.zsh;
    extraGroups = [ "networkmanager" "wheel" "docker" "libvirtd" ];
    packages = with pkgs; [];
  };

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  # Garbage collection and optimization
  nix.gc = {
    automatic = true;
    dates = [ "weekly" ];
    options = "--delete-older-than 14d";
  };
  
  nix.optimise = {
    automatic = true;
    dates = [ "monthly" ];
  };

  # Nix settings
  nix.settings.trusted-users = [ "root" "@wheel" "taimoor" ];
  nix.settings.trusted-substituters = [ "https://cache.flox.dev" ];
  nix.settings.trusted-public-keys = [ "flox-cache-public-1:7F4OyH7ZCnFhcze3fJdfyXYLQw/aV7GEed86nQ7IsOs=" ];

  # System packages
  environment.systemPackages = with pkgs; [
    vim
    wget
    gnome-software
    tailscale
    zoom-us
    gnomeExtensions.appindicator
    nextcloud-client
    signal-desktop
    xournalpp
    kitty
    kitty-themes
    gnome-terminal
    gnome-boxes
    pinentry-curses
    google-chrome
    direnv
    graphviz
    vlc
    proton-vpn
    proton-authenticator
    # pyenv dependencies
    gcc
    zlib
    gnumake
    libffi
    readline
    bzip2
    openssl
    ncurses
    pyenv
    xz
    # btrfs tooling (data disks use btrfs)
    btrfs-progs
    compsize
  ];

  # Fonts
  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
    nerd-fonts.fantasque-sans-mono
  ];
}
