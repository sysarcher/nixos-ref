{ config, pkgs, unstable, hermes, nix-openclaw, herdr, ... }:

let
  unstablePkgs = import unstable {
    system = pkgs.stdenv.hostPlatform.system;
    config.allowUnfree = true;
  };
  # Herdr TUI from the pinned upstream flake (v0.9.5), not nixpkgs.
  herdrTui = herdr.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  imports = [
    hermes.homeManagerModules.default
    nix-openclaw.homeManagerModules.openclaw
  ];

  home.username = "taimoor";
  home.homeDirectory = "/home/taimoor";
  home.stateVersion = "24.05";

  home.packages = with pkgs; [
    htop
    nodejs_24
    rustup
    ripgrep
    neovim
    clang
    jujutsu
    tree
    bottom
    pass
    dig
    unzip
    ghostscript
    groff
    pandoc
    tldr
    ngrok
    tmux
    unixtools.net-tools
    pwgen
    element-desktop
    lsof
    appimage-run
    bitwarden-cli
    bc
    gws
    unstablePkgs.opencode-desktop
    # opencode CLI (the terminal agent) alongside the desktop app above; both
    # 2.3.0 in this pin.
    unstablePkgs.opencode
    # pi coding agent (nixpkgs attr pi-coding-agent, binary is `pi`).
    unstablePkgs.pi-coding-agent
    # wl-copy/wl-paste: pi (and other TUIs) shell out to these for clipboard
    # access on Wayland.
    wl-clipboard
    unstablePkgs.zeroclaw
    # Herdr: TUI from the pinned v0.9.5 flake, desktop app + runtime (hc) from
    # unstable. The desktop app is a client of herdr-core; it doesn't use the TUI.
    herdrTui
    unstablePkgs.herdr-desktop
    unstablePkgs.herdr-core
  ];

  home.sessionVariables = {
    PYENV_ROOT = "$HOME/.pyenv";
    CPPFLAGS = "-I${pkgs.zlib.dev}/include -I${pkgs.libffi.dev}/include -I${pkgs.readline.dev}/include -I${pkgs.bzip2.dev}/include -I${pkgs.openssl.dev}/include -I${pkgs.xz.dev}/include";
    CXXFLAGS = "-I${pkgs.zlib.dev}/include -I${pkgs.libffi.dev}/include -I${pkgs.readline.dev}/include -I${pkgs.bzip2.dev}/include -I${pkgs.openssl.dev}/include -I${pkgs.xz.dev}/include";
    CFLAGS = "-I${pkgs.openssl.dev}/include";
    LDFLAGS = "-L${pkgs.zlib.out}/lib -L${pkgs.libffi.out}/lib -L${pkgs.readline.out}/lib -L${pkgs.bzip2.out}/lib -L${pkgs.openssl.out}/lib -L${pkgs.xz.out}";
    CONFIGURE_OPTS = "-with-openssl=${pkgs.openssl.dev}";
  };

  programs.git = {
    enable = true;
    settings.user.name = "T";
    settings.user.email = "sysarcher@users.noreply.github.com";
  };

  programs.vim = {
    enable = true;
    defaultEditor = true;
    plugins = with pkgs.vimPlugins; [
      vim-nix
      gruvbox
      vim-airline
    ];
    extraConfig = "colorscheme desert";
  };

  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    shellAliases = {
      k = "kubectl";
    };

    oh-my-zsh = {
      enable = true;
      plugins = [ "docker-compose" "docker" "direnv" ];
      theme = "dst";
    };

    initContent = ''
      bindkey '^f' autosuggest-accept
      alias fa='flox activate'
    '';
  };

  programs.fzf = {
    enable = true;
    enableZshIntegration = true;
  };

  programs.hermes-agent = {
    enable = true;
  };

  services.hermes-agent = {
    enable = true;
    # Default model: Wideband, a custom OpenAI-compatible endpoint. Hermes's
    # documented custom-endpoint shape is provider "custom" + base_url +
    # default; key_env names the variable holding the key, which lives only in
    # ~/.hermes/.env, so no secret value lands in config.yaml or the Nix store.
    settings.model = {
      provider = "custom";
      default = "deepseek-v4.1-flash";
      base_url = "https://wideband.dev/v1";
      key_env = "WIDEBAND_API_KEY";
    };
    environmentFiles = [ "/home/taimoor/.config/hermes/hermes.env" ];

    # Notion's hosted MCP server (~66 tools: search, pages, data sources,
    # calendar, meeting notes). auth = "oauth": the client registration and
    # tokens live outside the store in ~/.hermes/mcp-tokens/notion*.json, so no
    # secret is declared here. Re-login with `hermes mcp login notion`.
    settings.mcp_servers.notion = {
      url = "https://mcp.notion.com/mcp";
      auth = "oauth";
    };
  };

  # Declarative OpenClaw install (nix-openclaw, first-party flake).
  # Runtime state stays outside the store at stateDir below.
  # package: taken from nix-openclaw's own flake output, which builds against the
  # nixpkgs it pins. The overlay build (pkgs.openclaw) compiles against nixpkgs
  # 26.05, whose nodejs 24.21.0 bundles SQLite 3.51.2 -- openclaw 2026.9.5 refuses
  # to start on that ("not WAL-reset-safe"). The pinned build uses nodejs 24.20.0
  # with SQLite 3.53.3 and starts cleanly.
  # Model providers / channels / secrets: add under programs.openclaw.config and
  # programs.openclaw.environment (see the "Secrets" example in the nix-openclaw README).
  programs.openclaw = {
    enable = true;
    package = nix-openclaw.packages.${pkgs.stdenv.hostPlatform.system}.openclaw;
    stateDir = "/home/taimoor/.openclaw";

    # Nix-managed workspace bootstrap files. Materialized into
    # stateDir/workspace on activation and replaced each rebuild, so edit them
    # in this repo, never in the workspace.
    workspace.bootstrapFiles = {
      agents = ./workspace/AGENTS.md;
      soul = ./workspace/SOUL.md;
      tools = ./workspace/TOOLS.md;
      identity = ./workspace/IDENTITY.md;
      user = ./workspace/USER.md;
    };

    # DeepSeek is not built into openclaw core -- it ships as the runtime plugin
    # "deepseek" (@openclaw/deepseek-provider), which declares provider id
    # "deepseek", baseUrl https://api.deepseek.com and the model deepseek-flash.
    runtimePlugins = [ "deepseek" ];

    # Gateway auth token and the DeepSeek key: both held in openclaw's own local
    # secret store (mutable SQLite state, seeded with `openclaw secrets store set
    # ... --value-file`). Referencing them by source = "store" means BOTH the
    # gateway and every CLI command path (tui, health, doctor, models list)
    # resolve them locally -- unlike an "env" SecretRef, which only resolves where
    # the env var happens to be set.
    # No secret value enters the Nix store or git.
    config = {
      # Default model: the Wideband-hosted endpoint, registered below as the
      # custom provider "wideband". Model refs are provider/model, so this
      # selects wideband's deepseek-v4.1-flash row.
      agents.defaults.model = "wideband/deepseek-v4.1-flash";

      # A fixed token keeps CLI/app pairing stable across gateway restarts.
      # Without it openclaw mints a throwaway runtime token on every start.
      gateway.auth = {
        mode = "token";
        token = {
          source = "store";
          provider = "default";
          id = "OPENCLAW_GATEWAY_TOKEN";
        };
      };

      # Wideband: custom OpenAI-compatible endpoint (https://wideband.dev/v1).
      # The provider ID is ours to choose; it does not pick the protocol -- the
      # `api` adapter does. openai-completions is the /v1/chat/completions
      # adapter used by most OpenAI-compatible servers. A custom entry must
      # carry baseUrl and models[]. Unset model capabilities take openclaw's
      # defaults (input ["text"], contextWindow 200000, maxTokens 8192).
      models.providers.wideband = {
        baseUrl = "https://wideband.dev/v1";
        api = "openai-completions";
        models = [
          {
            id = "deepseek-v4.1-flash";
            name = "DeepSeek V4.1 Flash (Wideband)";
          }
        ];
        # Key sits in openclaw's own local secret store (mutable state, seeded
        # with `openclaw secrets store set WIDEBAND_API_KEY --value-file ...`).
        # Referenced by source = "store" so both the gateway and the CLI paths
        # resolve it; no secret value enters the Nix store or git.
        apiKey = {
          source = "store";
          provider = "default";
          id = "WIDEBAND_API_KEY";
        };
      };

      models.providers.deepseek.apiKey = {
        source = "store";
        provider = "default";
        id = "DEEPSEEK_API_KEY";
      };
    };
  };

  # nix-openclaw's module writes ~/.config/systemd/user/openclaw-gateway.service
  # but emits no [Install] section, so the unit is merely "linked" and never
  # enabled -- it stays inactive. This makes it start with the user manager.
  systemd.user.services.openclaw-gateway.Install.WantedBy = [ "default.target" ];

  programs.kitty = {
    enable = true;
    font = {
      name = "FantasqueSansM Nerd Font Mono";
      size = 14;
    };
    themeFile = "Catppuccin-Macchiato";
    settings = {
      enable_audio_bell = false;
      shell_integration = "no-rc";
    };
    keybindings = {
      "ctrl+shift+t" = "launch --cwd=current --type=tab";
    };
  };

  programs.vscode = {
    enable = true;
    package = unstablePkgs.vscode;
  };
}
