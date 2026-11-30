{ pkgs, lib, ... }:
let
  palette = import ../../config/stylix/palette.nix;
in
{
  home.packages = with pkgs; [
    # ── Ambient ──────────────────────────────────────────────────────────────────
    cava # audio visualiser — reacts to whatever's playing (great on a spare monitor)
    chafa # render images/video as terminal graphics (sixel/kitty/symbols)

    # ── Weather ──────────────────────────────────────────────────────────────────
    wego # terminal weather (forecast graphs); `wttr` alias hits wttr.in, no config

    # ── Toys / games ─────────────────────────────────────────────────────────────
    _2048-in-terminal
    nudoku # sudoku
    tty-solitaire # klondike — `ttysolitaire`
    vitetris # tetris
    freesweep # minesweeper
    chess-tui # chess vs. a UCI engine or a local opponent

    # ── Data TUI ─────────────────────────────────────────────────────────────────
    harlequin # SQL IDE in the terminal (DuckDB/SQLite/Postgres/…)
  ];

  # The terminal games ship no .desktop files either; these put them in the
  # launcher too (Terminal=true, so DMS opens them in kitty).
  xdg.desktopEntries =
    lib.mapAttrs
      (_: g: {
        inherit (g) name exec icon;
        terminal = true;
        categories = [
          "Game"
          g.category
        ];
      })
      {
        tty-solitaire = {
          name = "Solitaire";
          exec = "ttysolitaire";
          icon = "kpat";
          category = "CardGame";
        };
        freesweep = {
          name = "Minesweeper";
          exec = "freesweep";
          icon = "gnome-mines";
          category = "LogicGame";
        };
        chess-tui = {
          name = "Chess";
          exec = "chess-tui";
          icon = "gnome-chess";
          category = "BoardGame";
        };
        "2048-in-terminal" = {
          name = "2048";
          exec = "2048-in-terminal";
          icon = "gnome-2048";
          category = "LogicGame";
        };
        nudoku = {
          name = "Sudoku";
          exec = "nudoku";
          icon = "gnome-sudoku";
          category = "LogicGame";
        };
        vitetris = {
          name = "Tetris";
          exec = "vitetris";
          icon = "quadrapassel";
          category = "BlocksGame";
        };
      };

  xdg.configFile = {
    # Harlequin. Theme is a per-profile option, so the default profile exists
    # just to carry it (`harlequin file.duckdb` uses it, still DuckDB). Textual's
    # `gruvbox` is plain Gruvbox, not Material, but no custom-theme hook exists.
    # Connection profiles point at libpq services (`~/.pg_service.conf`, local,
    # never in this public repo) with passwords in `~/.pgpass`; `psql
    # service=<name>` and pgcli use the same entries. Profiles from different
    # Harlequin config files don't merge, so all of them live here.
    "harlequin/config.toml".text = ''
      default_profile = "local"

      [profiles.local]
      theme = "gruvbox"

      # harlequin -P uat
      [profiles.uat]
      theme = "gruvbox"
      adapter = "postgres"
      conn_str = ["service=uat"]
    '';

    # cava — Gruvbox Material Dark gradient
    "cava/config".text = ''
      [general]
      framerate = 60
      autosens = 1
      bars = 0
      bar_width = 3
      bar_spacing = 1
      lower_cutoff_freq = 20
      higher_cutoff_freq = 15000
      sleep_timer = 30

      [input]
      method = pipewire
      source = auto

      [output]
      method = ncurses
      channels = stereo

      [color]
      # 'default' = don't paint a background; the terminal's own (kitty,
      # background_opacity 0.75) shows through, keeping the subtle transparency
      background = 'default'
      # VU-meter gradient: green base, yellow mids, red peaks
      gradient = 1
      gradient_count = 4
      gradient_color_1 = '${palette.green}'
      gradient_color_2 = '${palette.yellow}'
      gradient_color_3 = '${palette.orange}'
      gradient_color_4 = '${palette.red}'

      [smoothing]
      # 0–100 scale (cava divides by 100; a float like 0.77 parses as ~0 and
      # disables smoothing). Higher = smoother/slower, lower = snappier/noisier.
      noise_reduction = 10
      monstercat = 1
    '';
  };
}
