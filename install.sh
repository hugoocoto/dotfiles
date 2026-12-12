#!/bin/bash
set -euo pipefail

# Usage:
#   curl -fsSL https://raw.githubusercontent.com/hugoocoto/dotfiles/main/install.sh | bash
#   bash install.sh [--yes | --no-optional]

REPO="${DOTFILES_REPO:-https://github.com/hugoocoto/dotfiles.git}"
DOTS="${DOTFILES_DIR:-$HOME/dotfiles}"
MODE="interactive"

for arg in "$@"; do
    case "$arg" in
        -y|--yes) MODE="yes" ;;
        --no-optional) MODE="none" ;;
        -h|--help)
            echo "Usage: $0 [--yes | --no-optional]"
            exit 0
            ;;
        *) echo "Unknown option: $arg" >&2; exit 1 ;;
    esac
done

has_tty() { ( : </dev/tty ) 2>/dev/null; }

ask() {
    local prompt="$1" default="${2:-y}" ans=""
    case "$MODE" in
        none) return 1 ;;
        yes)  [[ "$default" == "y" ]] && return 0 || return 1 ;;
    esac
    local hint="Y/n"; [[ "$default" == "n" ]] && hint="y/N"
    if has_tty; then
        read -rp "$prompt [$hint] " ans </dev/tty || true
    fi
    ans="${ans:-$default}"
    [[ "$ans" =~ ^[Yy]$ ]]
}

list_managed_files() {
    local files
    files="$(git -C "$DOTS" ls-files -z | tr '\0' '\n')"
    if [ -f "$DOTS/.dotignore" ]; then
        while IFS= read -r pattern || [ -n "$pattern" ]; do
            [[ "$pattern" =~ ^#|^$ ]] && continue
            if [[ "$pattern" == */ ]]; then
                files="$(awk -v p="$pattern" 'index($0, p) != 1' <<< "$files")"
            else
                files="$(grep -vxF "$pattern" <<< "$files" || true)"
            fi
        done < "$DOTS/.dotignore"
    fi
    printf '%s\n' "$files"
}

backup_conflicts() {
    local f dst bak
    while IFS= read -r f; do
        [ -z "$f" ] && continue
        dst="$HOME/$f"
        if [ -e "$dst" ] && [ ! -L "$dst" ]; then
            bak="$dst.bak"
            [ -e "$bak" ] && bak="$dst.$(date +%s).bak"
            echo "BAK - $dst -> $bak"
            mv "$dst" "$bak"
        fi
    done < <(list_managed_files)
}

install_system_configs() {
    local src dst
    [ -d "$DOTS/system/etc" ] || return 0
    while IFS= read -r -d '' src; do
        dst="/etc/${src#"$DOTS/system/etc/"}"
        if [ -f "$dst" ] && ! cmp -s "$src" "$dst"; then
            sudo cp -a "$dst" "$dst.bak"
        fi
        sudo install -Dm644 "$src" "$dst"
        echo "ETC - $dst"
    done < <(find "$DOTS/system/etc" -type f -print0)
}

main() {
    [ -f /etc/arch-release ] && command -v pacman &>/dev/null || {
        echo "Error: this installer targets Arch Linux." >&2
        exit 1
    }
    [ "$EUID" -ne 0 ] || {
        echo "Error: run as a regular user, not root." >&2
        exit 1
    }

    if has_tty; then sudo -v </dev/tty; else sudo -v; fi

    # 1. Bootstrap git and clone/update repo
    sudo pacman -Sy --needed --noconfirm git base-devel
    if [ -d "$DOTS/.git" ]; then
        if [ -z "${DOTFILES_SKIP_PULL:-}" ] && git -C "$DOTS" symbolic-ref -q HEAD >/dev/null; then
            git -C "$DOTS" pull --ff-only || true
        fi
    else
        git clone "$REPO" "$DOTS"
    fi

    # 2. Optional mirrorlist update
    if ask "Update pacman mirrorlist with reflector?" n; then
        local country="France"
        if [ "$MODE" = "interactive" ] && has_tty; then
            read -rp "Reflector country [France]: " input </dev/tty || true
            country="${input:-France}"
        fi
        sudo pacman -S --needed --noconfirm reflector
        sudo reflector --country "$country" --fastest 10 --protocol https --sort rate --save /etc/pacman.d/mirrorlist
    fi

    # 3. Install Arch packages
    mapfile -t pkgs < <(sed 's/#.*//; s/[[:space:]]//g; /^$/d' "$DOTS/packages.txt")
    sudo pacman -Syu --needed --noconfirm "${pkgs[@]}"

    # 4. Create expected directories, backup conflicts, deploy symlinks
    mkdir -p \
        "$HOME/Pictures/Screenshots" \
        "$HOME/Pictures/Wallpapers/walls" \
        "$HOME/Documents" \
        "$HOME/code" \
        "$HOME/.local/bin" \
        "$HOME/.local/share/pm/bin"
    backup_conflicts
    "$DOTS/update.sh"

    if command -v gsettings &>/dev/null; then
        if [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
            gsettings set org.gnome.desktop.interface color-scheme prefer-dark 2>/dev/null || true
        elif command -v dbus-run-session &>/dev/null; then
            dbus-run-session -- gsettings set org.gnome.desktop.interface color-scheme prefer-dark 2>/dev/null || true
        fi
    fi

    if [ -f "$HOME/.config/clocks-theme/open-first.c" ] && command -v cc &>/dev/null && command -v pkg-config &>/dev/null; then
        mkdir -p "$HOME/.cache/clocks-theme"
        # shellcheck disable=SC2046
        cc -shared -fPIC -O2 "$HOME/.config/clocks-theme/open-first.c" \
            -o "$HOME/.cache/clocks-theme/open-first.so" \
            $(pkg-config --cflags --libs gtk4) -ldl
    fi

    export PATH="$HOME/.local/share/pm/bin:$HOME/.local/bin:$PATH"
    [ -e /dev/fuse ] || export APPIMAGE_EXTRACT_AND_RUN=1

    # 5. Optional /etc configs (keyd)
    if ask "Install /etc configs (keyd)?" y; then
        install_system_configs
    fi

    # 6. Optional systemd services
    if ask "Enable systemd services (NetworkManager, keyd, bluetooth, PipeWire)?" y; then
        if [ -d /run/systemd/system ]; then
            sudo systemctl enable --now NetworkManager keyd bluetooth
            systemctl --user enable --now pipewire pipewire-pulse wireplumber 2>/dev/null || true
        else
            echo "Note: systemd not running as PID 1; skipping systemctl."
        fi
    fi

    # 7. Optional GitHub CLI auth (avoids 60 req/hr API limit in pm)
    if ! gh auth status &>/dev/null && ask "Log in to GitHub CLI (recommended before pm)?" n; then
        gh auth login </dev/tty
    fi

    # 8. Optional pm bootstrap and custom tools
    if ask "Bootstrap pm and install custom tools (nvim, zrun, mybar, etc.)?" y; then
        local pm_bin="$HOME/.local/share/pm/bin/pm"
        if [ ! -x "$pm_bin" ]; then
            curl -fsSL "https://github.com/hugoocoto/pm/releases/download/nightly/pm-x86_64.AppImage" -o "$pm_bin"
            chmod +x "$pm_bin"
        fi
        "$pm_bin"
    fi

    # 9. Optional Neovim plugin pre-warm
    if command -v nvim &>/dev/null && ask "Pre-install Neovim plugins headlessly?" y; then
        nvim --headless +qa || true
    fi

    # 10. Optional font/desktop caches and default browser
    if ask "Refresh font/desktop caches and set Helium as default browser?" y; then
        fc-cache -f
        update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
        xdg-mime default helium.desktop x-scheme-handler/http x-scheme-handler/https text/html 2>/dev/null || true
    fi

    # 11. Opt-in hardware-specific scripts
    if ask "Apply NVIDIA DynamicPowerManagement fix (laptop GPU/touchpad)?" n; then
        "$DOTS/.local/bin/apply-nvidia-fix.sh"
    fi
    if ask "Install MSI EC driver and MControlCenter?" n; then
        "$DOTS/.local/bin/install-mcontrolcenter.sh"
    fi

    echo "Done! Log out and back in on tty1 to start Hyprland."
}

main "$@"
