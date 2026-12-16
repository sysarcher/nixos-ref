# nix configuration
My nix reference

## Setup
First, clone this repo and run:

```bash
tack update
sudo nixos-rebuild switch --flake .#hp
```

Inputs are declared in `.tack/pins.toml` and resolved into
`.tack/pins.lock.json`; `tack update` refreshes that lock file. (`nix flake
update` is intentionally a no-op here — the flake declares no inputs.)

## Updating

```bash
tack look      # show upstream drift
tack update    # advance the pins
sudo nixos-rebuild switch --flake .#hp
tack undo      # roll the pins back if a rebuild regresses
```
