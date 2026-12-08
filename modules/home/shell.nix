# modules/home/shell.nix — Zsh, Starship, fzf, zoxide, tmux, and shell aliases/functions.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  palette = import ../../config/stylix/palette.nix;
  # tmux's session pill: red while the prefix (Ctrl+A) is armed, blue in copy
  # mode, yellow otherwise — so you can see a pending prefix key.
  tmuxPill = "#{?client_prefix,${palette.red},#{?pane_in_mode,${palette.blue},${palette.yellow}}}";
in
{
  programs = {
    # ── Zsh ───────────────────────────────────────────────────────────────────────
    zsh = {
      enable = true;

      history = {
        size = 50000;
        save = 50000;
        path = "${config.xdg.dataHome}/zsh/history";
        extended = true;
        ignoreDups = true;
        ignoreSpace = true;
        share = true;
        expireDuplicatesFirst = true;
      };

      autosuggestion.enable = true;
      syntaxHighlighting.enable = true;
      historySubstringSearch.enable = true;

      sessionVariables = {
        # The real binary — `zed` is only a shell alias, which git and friends
        # can't see when they exec $EDITOR directly.
        EDITOR = "zeditor --wait";
        VISUAL = "zeditor --wait";
        MANPAGER = "less -R --use-color -Dd+r -Du+b";
      };

      shellAliases = {
        # Bat (configured in home/max/cli.nix)
        cat = "bat --paging=never";
        less = "bat --paging=always";

        # eza (modern ls). Its flags (icons, git, dirs first, colour) are in
        # programs.eza in home/max/cli.nix, which defines `eza` as an alias
        # carrying them; zsh expands that inside these.
        ls = "eza";
        ll = "eza -la";
        l = "eza -la";
        la = "eza -a";
        lt = "eza -aT --level=2";
        "l." = "eza -a | grep '\\.'";

        # General
        ".." = "cd ..";
        "..." = "cd ../..";
        "...." = "cd ../../..";
        grep = "grep --color=auto";
        df = "df -h";
        du = "du -h";
        free = "free -h";

        # Safety nets
        rm = "rm -i";
        cp = "cp -i";
        mv = "mv -i";

        # NixOS package management
        nixup = "nh os switch /etc/nixos";
        nixsrch = "nix search nixpkgs";
        nixtmp = "nix-shell -p";
        # Same retention as base.nix's weekly programs.nh.clean timer — a raw
        # nix-collect-garbage -d here would wipe every rollback generation.
        gcclean = "nh clean all --keep 10 --keep-since 3d";
        flkupd = "nix flake update";

        # System management (systemd)
        srestart = "sudo systemctl restart";
        sstatus = "sudo systemctl status";
        senable = "sudo systemctl enable";
        sdisable = "sudo systemctl disable";
        jctl = "journalctl -xe";

        # Git
        g = "git";
        gs = "git status";
        ga = "git add";
        gaa = "git add --all";
        gc = "git commit -v";
        gcm = "git commit -m";
        gp = "git push";
        gpl = "git pull";
        gd = "git diff";
        gl = "git log --oneline --graph --decorate";
        gco = "git checkout";
        gb = "git branch";
        gba = "git branch -a";

        # Podman (docker-compatible aliases)
        d = "podman";
        p = "podman";
        dc = "podman-compose";
        dps = "podman ps";
        dpsa = "podman ps -a";
        dim = "podman images";
        dex = "podman exec -it";
        dlog = "podman logs -f";

        # Python
        py = "python";
        py3 = "python3";
        venv = "python -m venv";
        # .venv first (mkvenv's default), then venv.
        activate = "source .venv/bin/activate 2>/dev/null || source venv/bin/activate";

        # Rust / Cargo
        c = "cargo";
        cb = "cargo build";
        cr = "cargo run";
        ct = "cargo test";
        # ck, not cc: cc is the C compiler
        ck = "cargo check";
        cu = "cargo update";

        # Node / npm
        nr = "npm run";
        ni = "npm install";
        nid = "npm install --save-dev";
        nt = "npm test";
        nb = "npm run build";
        ns = "npm start";

        # App shortcuts
        zed = "zeditor";
        chrome = "google-chrome-stable";

        # Ambient / weather (no install — hits wttr.in)
        wttr = "curl -s 'wttr.in/?F'";
        weather = "wttr";
      };

      initContent = lib.mkMerge [
        # fzf-tab: Tab completion through fzf. Its own slot rather than
        # programs.zsh.plugins (HM sources those at 900): it must come after
        # compinit (570) and after fzf's integration (910), whose completion.zsh
        # rebinds Tab, but before syntax-highlighting (1200), which wraps widgets.
        # Autosuggestions (700) re-wraps widgets every prompt, so it can go first.
        (lib.mkOrder 920 ''
          source ${pkgs.zsh-fzf-tab}/share/fzf-tab/fzf-tab.plugin.zsh
          zstyle ':completion:*' menu no
          zstyle ':completion:*:descriptions' format '[%d]'
          zstyle ':completion:*' list-colors ''${(s.:.)LS_COLORS}
          zstyle ':fzf-tab:*' switch-group '<' '>'
          zstyle ':fzf-tab:complete:(cd|z|eza|ls):*' fzf-preview 'eza -1 --color=always --icons $realpath'
          zstyle ':fzf-tab:complete:(bat|cat|less|zeditor):*' fzf-preview '[[ -d $realpath ]] && eza -1 --color=always --icons $realpath || bat --color=always --style=numbers --line-range=:200 $realpath'
          zstyle ':fzf-tab:complete:systemctl-*:*' fzf-preview 'SYSTEMD_COLORS=1 systemctl status $word'
        '')
        ''
          # ── Key bindings ────────────────────────────────────────────────────────
          bindkey '^[[A'  history-substring-search-up
          bindkey '^[[B'  history-substring-search-down
          bindkey '^[[H'  beginning-of-line
          bindkey '^[[F'  end-of-line
          bindkey '^[[3~' delete-char

          # ESC-ESC to prepend/remove sudo
          sudo-command-line() {
            [[ -z $BUFFER ]] && zle up-history
            if [[ $BUFFER == sudo\ * ]]; then
              LBUFFER="''${LBUFFER#sudo }"
            else
              LBUFFER="sudo $LBUFFER"
            fi
          }
          zle -N sudo-command-line
          bindkey '\e\e' sudo-command-line

          # CTRL-f — tmux-sessionizer
          bindkey -s '^f' 'tmux-sessionizer\n'

          # Tells kitty that tmux is attached, so its Ctrl+V map steps aside and
          # tmux's C-v binding (tmux extraConfig below) chooses between Claude's
          # image paste and a text paste. tmux-sessionizer does the same around
          # its attach. The OSC is explained at the claude() wrapper.
          tmux() {
            local rc
            [[ -n ''${KITTY_WINDOW_ID-} && -z ''${TMUX-} ]] && printf '\e]1337;SetUserVar=in_tmux=MQ==\a'
            command tmux "$@"
            rc=$?
            [[ -n ''${KITTY_WINDOW_ID-} && -z ''${TMUX-} ]] && printf '\e]1337;SetUserVar=in_tmux\a'
            return $rc
          }

          # PATH additions (~/.local/bin, cargo, go) are home.sessionPath in
          # home/max/cli.nix.

          # ── Rust ─────────────────────────────────────────────────────────────────
          [[ -f "$HOME/.cargo/env" ]] && source "$HOME/.cargo/env"

          # fzf's key bindings come from programs.fzf below, and kubectl's
          # completion from the _kubectl the package installs into site-functions.

          # ── Shell functions ───────────────────────────────────────────────────────
          mkcd() { mkdir -p "$1" && cd "$1"; }

          # open a.pdf b.png → each in its default app (xdg-open takes one file);
          # bare `open` opens the current folder. Output discarded: it's app noise.
          open() { local f; for f in "''${@:-.}"; do xdg-open "$f" >/dev/null 2>&1; done; }

          extract() {
            if [ -f "$1" ]; then
              case "$1" in
                *.tar.bz2)  tar xjf "$1"    ;;
                *.tar.gz)   tar xzf "$1"    ;;
                *.bz2)      bunzip2 "$1"    ;;
                *.rar)      unrar x "$1"    ;;
                *.gz)       gunzip "$1"     ;;
                *.tar)      tar xf "$1"     ;;
                *.tgz)      tar xzf "$1"    ;;
                *.zip)      unzip "$1"      ;;
                *.Z)        uncompress "$1" ;;
                *.7z)       7z x "$1"       ;;
                *)          echo "'$1' cannot be extracted via extract()" ;;
              esac
            else
              echo "'$1' is not a valid file"
            fi
          }

          # nixshell hello ripgrep -c rg … → nix shell nixpkgs#hello nixpkgs#ripgrep -c rg …
          # Package names up to the first flag get the prefix; the rest passes through.
          nixshell() {
            local -a pkgs
            while (( $# )) && [[ $1 != -* ]]; do pkgs+=("nixpkgs#$1"); shift; done
            nix shell "''${pkgs[@]}" "$@"
          }
          qfind()  { find . -iname "*$1*"; }
          psgrep() { ps aux | grep -v grep | grep -i -e VSZ -e "$1"; }
          gcl()    { git clone "$1" && cd "$(basename "$1" .git)"; }
          mkvenv() { python -m venv "''${1:-.venv}" && source "''${1:-.venv}/bin/activate"; }
          serve()  { python -m http.server "''${1:-8000}"; }
          dclean() { podman system prune -af --volumes; }

          sysup() {
            nh os switch /etc/nixos
            command -v rustup &>/dev/null && rustup update
          }

          # Build first, then decide how to apply. A live `switch` is unsafe when
          # the new generation swaps out:
          #   • systemd — the manager re-execs and restarts the Wayland session
          #     (Hyprland dies, desktop freezes);
          #   • the kernel — the running one can't load the new generation's
          #     modules;
          #   • the NVIDIA module — userspace jumps to the new driver while the
          #     old nvidia.ko stays loaded, so new GL/Vulkan clients fail and
          #     nvidia-persistenced won't start (and nh aborts before setting the
          #     boot entry, leaving the generation half-applied).
          # Any of these stages it for next boot instead. Kernel and NVIDIA are
          # compared against the *booted* system — what's actually loaded — so a
          # past live switch that changed them still counts.
          _nixup_storename() {
            # /nix/store/<hash>-<name>/… -> <name>; empty input -> "none"
            [[ -n "$1" ]] || { echo none; return; }
            echo "$1" | sed -E 's|^/nix/store/[^-]+-([^/]+).*|\1|'
          }
          _nixup_nvko() {
            find -L "$1/kernel-modules/lib/modules/" -name 'nvidia.ko*' -print -quit 2>/dev/null \
              | xargs -r readlink -f
          }
          nixup-safe() {
            local flake=/etc/nixos host new_top cur new reasons=()
            host=$(hostname)
            echo ":: building configuration for $host …"
            new_top=$(nix build --no-link --print-out-paths \
              "$flake#nixosConfigurations.$host.config.system.build.toplevel") || {
              echo ":: build failed — nothing applied"; return 1;
            }

            # Full store paths, not names: a same-version rebuild (a dependency
            # bump, as on 2026-11-30) still re-execs. Checked against booted as
            # well as current, since a switch that died mid-way leaves current
            # already new — and a session it killed leaves a stale uwsm
            # bindpid unit, whose OnSuccess fires on the next user-manager
            # re-exec and kills the session again. Only a reboot clears that.
            new=$(readlink -f "$new_top/systemd")
            for cur in /run/current-system /run/booted-system; do
              cur=$(readlink -f "$cur/systemd")
              if [[ "$cur" != "$new" ]]; then
                reasons+=("systemd   $(_nixup_storename "$cur") (''${cur:11:8})  ->  $(_nixup_storename "$new") (''${new:11:8})  (re-exec restarts Hyprland)")
                break
              fi
            done

            cur=$(_nixup_storename "$(readlink -f /run/booted-system/kernel)")
            new=$(_nixup_storename "$(readlink -f "$new_top/kernel")")
            [[ "$cur" != "$new" ]] && reasons+=("kernel    $cur  ->  $new  (new modules won't load)")

            cur=$(_nixup_storename "$(_nixup_nvko /run/booted-system)")
            new=$(_nixup_storename "$(_nixup_nvko "$new_top")")
            [[ "$cur" != "$new" ]] && reasons+=("nvidia    $cur  ->  $new  (userspace/module mismatch)")

            if (( ''${#reasons[@]} )); then
              echo ":: not safe to switch live:"
              printf '     %s\n' "''${reasons[@]}"
              echo ":: staging for next boot instead."
              nh os boot "$flake" || return 1
              echo ":: staged. reboot to apply:  systemctl reboot"
            else
              echo ":: systemd, kernel and nvidia unchanged — live switch is safe."
              nh os switch "$flake"
            fi
          }

          # Claude Code binds Ctrl+V to its clipboard image paste, but kitty maps the
          # same key to paste_from_clipboard and a kitty `map` consumes the key before
          # any byte reaches the pty. apps.nix therefore carries a conditional map that
          # steps aside while the `in_claude` kitty user var is set; this wrapper owns
          # the var's lifetime. OSC 1337 SetUserVar takes a base64 value (MQ== is "1");
          # the same sequence with no `=value` unsets it. Skipped inside tmux:
          # tmux swallows the OSC, and a window-wide var would outlive a switch
          # to another tmux window anyway — there in_tmux and tmux's per-pane
          # C-v binding do the job.
          claude() {
            local rc
            [[ -n ''${KITTY_WINDOW_ID-} && -z ''${TMUX-} ]] && printf '\e]1337;SetUserVar=in_claude=MQ==\a'
            command claude "$@"
            rc=$?
            [[ -n ''${KITTY_WINDOW_ID-} && -z ''${TMUX-} ]] && printf '\e]1337;SetUserVar=in_claude\a'
            return $rc
          }

          copypath() { print -n "''${1:-$PWD}" | wl-copy && echo "Copied: ''${1:-$PWD}"; }
          copyfile() { wl-copy < "$1" && echo "Copied: $1"; }

          fcd() {
            local dir
            dir=$(find "''${1:-.}" -type d 2>/dev/null | fzf +m) && cd "$dir"
          }

          # ── Local overrides ───────────────────────────────────────────────────────
          [[ -f ~/.zshrc.local ]] && source ~/.zshrc.local
        ''
      ];
    };

    # ── Starship prompt ────────────────────────────────────────────────────────────
    starship = {
      enable = true;
      enableZshIntegration = true;
      settings = {
        "$schema" = "https://starship.rs/config-schema.json";

        format = lib.concatStrings [
          "$os"
          "$username"
          "[](fg:${palette.bg1})"
          "$directory"
          "[](fg:${palette.bg1} bg:${palette.bg2})"
          "$git_branch"
          "$git_status"
          "[](fg:${palette.bg2} bg:${palette.bg3})"
          "$python$nodejs$rust$golang$java"
          "[](fg:${palette.bg3})"
          "$time"
          "\n$character"
        ];

        os = {
          disabled = false;
          style = "fg:${palette.purple}";
        };
        username = {
          show_always = true;
          style_user = "fg:${palette.fg}";
          style_root = "fg:${palette.red}";
          format = "[$user ]($style)";
          disabled = false;
        };
        directory = {
          style = "bg:${palette.bg1} fg:${palette.blue}";
          format = "[ $path ]($style)";
          truncation_length = 3;
          truncation_symbol = "…/";
          substitutions = {
            "Documents" = "󰈙 ";
            "Downloads" = "󰉍 ";
            "Music" = "󰝚 ";
            "Pictures" = "󰉏 ";
            "Projects" = "󰲋 ";
            ".config" = "󰒓 ";
          };
        };
        git_branch = {
          symbol = "";
          style = "bg:${palette.bg2} fg:${palette.green}";
          format = "[ $symbol $branch ]($style)";
        };
        git_status = {
          style = "bg:${palette.bg2} fg:${palette.red}";
          format = "[$all_status$ahead_behind ]($style)";
          conflicted = "⚡";
          ahead = "⇡\${count}";
          behind = "⇣\${count}";
          diverged = "⇕⇡\${ahead_count}⇣\${behind_count}";
          up_to_date = "✓";
          untracked = "?";
          modified = "!";
          staged = "+";
          renamed = "»";
          deleted = "✘";
        };
        python = {
          symbol = "";
          style = "bg:${palette.bg3} fg:${palette.yellow}";
          format = "[ $symbol ($version) ]($style)";
        };
        nodejs = {
          symbol = "";
          style = "bg:${palette.bg3} fg:${palette.green}";
          format = "[ $symbol ($version) ]($style)";
        };
        rust = {
          symbol = "";
          style = "bg:${palette.bg3} fg:${palette.orange}";
          format = "[ $symbol ($version) ]($style)";
        };
        golang = {
          symbol = "";
          style = "bg:${palette.bg3} fg:${palette.aqua}";
          format = "[ $symbol ($version) ]($style)";
        };
        java = {
          symbol = "";
          style = "bg:${palette.bg3} fg:${palette.red}";
          format = "[ $symbol ($version) ]($style)";
        };
        time = {
          disabled = false;
          time_format = "%H:%M";
          style = "fg:${palette.bg4}";
          format = "[ 󰥔 $time ]($style)";
        };
        character = {
          success_symbol = "[❯](bold fg:${palette.green})";
          error_symbol = "[❯](bold fg:${palette.red})";
          vimcmd_symbol = "[❮](bold fg:${palette.purple})";
        };
      };
    };

    # ── fzf ────────────────────────────────────────────────────────────────────────
    fzf = {
      enable = true;
      enableZshIntegration = true;
      defaultCommand = "fd --type f --hidden --follow --exclude .git";
      changeDirWidgetCommand = "fd --type d --hidden --follow --exclude .git";
      fileWidgetCommand = "fd --type f --hidden --follow --exclude .git";
      defaultOptions = [
        "--height 40%"
        "--border rounded"
        "--multi"
      ];
    };

    # ── yazi (TUI file manager) ────────────────────────────────────────────────────
    # Managed here rather than as a system package so Stylix's yazi target
    # themes it. `y` is the cd-on-exit wrapper (yazi's own recommended name).
    yazi = {
      enable = true;
      enableZshIntegration = true;
      shellWrapperName = "y";
    };

    # ── zoxide (better cd) ─────────────────────────────────────────────────────────
    zoxide = {
      enable = true;
      enableZshIntegration = true;
      options = [ "--cmd cd" ];
    };

    # ── atuin (SQLite-backed shell history, fuzzy Ctrl-R) ──────────────────────────
    atuin = {
      enable = true;
      enableZshIntegration = true;
      # Keep the existing up-arrow history-substring-search binding; atuin takes Ctrl-R.
      flags = [ "--disable-up-arrow" ];
      settings = {
        style = "compact";
        inline_height = 25;
        show_preview = true;
        update_check = false;
        theme.name = "gruvbox-material";
      };
      # No Stylix target for atuin; the names are atuin's semantic slots
      # (docs.atuin.sh/guide/theming), filled from the shared palette.
      themes.gruvbox-material = {
        theme.name = "gruvbox-material";
        colors = {
          Base = palette.fg;
          Title = palette.yellow;
          Guidance = palette.blue;
          Important = palette.orange;
          Annotation = palette.aqua;
          Muted = palette.gray;
          AlertInfo = palette.green;
          AlertWarn = palette.yellow;
          AlertError = palette.red;
        };
      };
    };

    # ── tmux ───────────────────────────────────────────────────────────────────────
    tmux = {
      enable = true;
      prefix = "C-a";
      mouse = true;
      historyLimit = 50000;
      baseIndex = 1;
      keyMode = "vi";
      terminal = "tmux-256color";
      escapeTime = 0;
      focusEvents = true;

      extraConfig = ''
        set -ga terminal-overrides ",xterm-256color:Tc"
        setw -g pane-base-index 1
        set  -g renumber-windows on
        set  -g set-clipboard on

        # Vim-style copy mode
        bind -T copy-mode-vi v   send -X begin-selection
        bind -T copy-mode-vi y   send -X copy-selection-and-cancel
        bind -T copy-mode-vi C-v send -X rectangle-toggle

        # Intuitive splits (open in current path)
        unbind '"'
        unbind %
        bind | split-window -h -c "#{pane_current_path}"
        bind - split-window -v -c "#{pane_current_path}"
        bind c new-window      -c "#{pane_current_path}"

        # Vim-style pane navigation
        bind h select-pane -L
        bind j select-pane -D
        bind k select-pane -U
        bind l select-pane -R

        # Pane resize
        bind -r H resize-pane -L 5
        bind -r J resize-pane -D 5
        bind -r K resize-pane -U 5
        bind -r L resize-pane -R 5

        # The server is a systemd user service (below), started with the
        # session; these reach panes created after a later attach, so a
        # re-login's new Wayland/Hyprland values follow.
        set -ga update-environment " WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE"

        # Ctrl+V — kitty steps aside while tmux is attached (the in_tmux user
        # var, see apps.nix), so the key arrives here. A pane running Claude
        # Code gets the raw key for its clipboard image paste; any other pane
        # gets the Wayland clipboard's text, bracketed if the program asked.
        bind -n C-v if -F "#{m:*claude*,#{pane_current_command}}" \
          "send-keys C-v" \
          "run 'wl-paste -n -t text | tmux load-buffer -b wl-clip -' ; paste-buffer -p -d -b wl-clip"

        # Sessionizer — in a popup: run-shell has no TTY, so fzf can't start
        bind   f display-popup -E -w 80% -h 75% -T " projects " "tmux-sessionizer"
        bind C-f display-popup -E -w 80% -h 75% -T " projects " "tmux-sessionizer"

        # Reload config
        bind r source-file ${config.xdg.configHome}/tmux/tmux.conf \; display "Config reloaded"

        # ── Theme — Gruvbox Material Dark ─────────────────────────────────────────
        set -g status on
        set -g status-interval  5
        set -g status-position  bottom
        set -g status-justify   left
        # bg=default leaves the bar unpainted so kitty's translucency shows
        # through; the segments keep their own fills, capped with Nerd Font
        # powerline glyphs that fade into the (transparent) bar.
        set -g status-style     "bg=default"
        set -g status-left-length  80
        set -g status-right-length 150

        set -g status-left \
          "#[fg=${palette.bg0},bg=${tmuxPill},bold] #{?client_prefix,PREFIX ,}#{?pane_in_mode,COPY ,}#S #[fg=${tmuxPill},bg=${palette.bg1},nobold]#[fg=${palette.fg},bg=${palette.bg1}] #{b:pane_current_path} #[fg=${palette.bg1},bg=default] "
        set -g status-right \
          "#[fg=${palette.bg1},bg=default]#[fg=${palette.fg},bg=${palette.bg1}] %H:%M #[fg=${palette.bg2},bg=${palette.bg1}]#[fg=${palette.fg},bg=${palette.bg2}] %d %b #[fg=${palette.blue},bg=${palette.bg2}]#[fg=${palette.bg0},bg=${palette.blue},bold] #h "

        set -g window-status-format \
          "#[fg=${palette.bg1},bg=default]#[fg=${palette.fg},bg=${palette.bg1}]#I  #W#[fg=${palette.bg1},bg=default] "
        set -g window-status-current-format \
          "#[fg=${palette.yellow},bg=default]#[fg=${palette.bg0},bg=${palette.yellow},bold]#I  #W#[fg=${palette.yellow},bg=default,nobold] "
        set -g window-status-separator ""

        set -g pane-border-style        "fg=${palette.bg2}"
        set -g pane-active-border-style "fg=${palette.blue}"
        set -g message-style            "bg=${palette.bg1},fg=${palette.fg}"
        set -g message-command-style    "bg=${palette.bg1},fg=${palette.fg}"
        set -g mode-style               "bg=${palette.yellow},fg=${palette.bg0}"
        set -g popup-border-lines       rounded
        set -g popup-border-style       "fg=${palette.yellow}"
      '';
    };
  };

  # The tmux server as a user service, so sessions (and the claude runs in
  # them) outlive kitty and a crashed or restarted Hyprland: a server spawned
  # by the first `tmux` lives in kitty's app scope and dies with it. Started
  # with the graphical session (for WAYLAND_DISPLAY etc.) but not PartOf it,
  # so stopping the session doesn't stop it. Forking, so `systemctl start`
  # returns once the socket is up; exit-empty off keeps an empty server
  # alive. keep-old: a nixup that changes this unit leaves the running server
  # and its sessions alone.
  #
  # Never touch a server that isn't ours. If one already holds the socket (a
  # kitty-spawned one), `start-server` just talks to it and exits, systemd
  # finds nothing running and stops the unit — and an ExecStop of
  # `tmux kill-server` then killed that foreign server and every session in
  # it (2026-12-08). So: ExecCondition skips the start while any server
  # answers (`tmux ls` exits 0 even with no sessions), and there is no
  # ExecStop — stopping the unit kills only its own cgroup's server.
  systemd.user.services.tmux =
    let
      tmux = "${config.programs.tmux.package}/bin/tmux";
    in
    {
      Unit = {
        Description = "tmux server";
        After = [ "graphical-session.target" ];
        X-SwitchMethod = "keep-old";
      };
      Service = {
        Type = "forking";
        Environment = [ "TMUX_TMPDIR=%t" ];
        ExecCondition = "${pkgs.runtimeShell} -c '! ${tmux} ls >/dev/null 2>&1'";
        ExecStart = "${tmux} start-server \\; set -g exit-empty off";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
}
