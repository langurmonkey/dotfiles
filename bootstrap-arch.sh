
#!/usr/bin/env bash

set -euo pipefail

# ============================================================
# Configuration
# ============================================================

INSTALL_ALL=false

INSTALLED_GROUPS=()
SKIPPED_GROUPS=()
FAILED_GROUPS=()

# Colors
RED=$'\033[0;31m'
GREEN=$'\033[0;32m'
YELLOW=$'\033[0;33m'
BLUE=$'\033[0;34m'
CYAN=$'\033[0;36m'
BOLD=$'\033[1m'
DIM=$'\033[2m'
RESET=$'\033[0m'

# ============================================================
# Helper functions
# ============================================================

section() {
    printf '\n%s%s' "$BOLD" "$BLUE"
    printf '%s\n' "============================================================"
    printf '  %s\n' "$1"
    printf '%s\n' "============================================================"
    printf '%s' "$RESET"
}

info() {
    printf '%s[INFO]%s %s\n' "$CYAN" "$RESET" "$*"
}

success() {
    printf '%s[ OK ]%s %s\n' "$GREEN" "$RESET" "$*"
}

warning() {
    printf '%s[WARN]%s %s\n' "$YELLOW" "$RESET" "$*"
}

error() {
    printf '%s[FAIL]%s %s\n' "$RED" "$RESET" "$*" >&2
}

confirm() {
    local answer

    while true; do
        printf '%s%s [Y/n]: %s' "$YELLOW" "$1" "$RESET"
        read -r answer || return 1

        case "${answer,,}" in
            ""|y|yes) return 0 ;;
            n|no)     return 1 ;;
            *)        warning "Please answer y or n." ;;
        esac
    done
}

summary() {
    section "Installation summary"

    printf '%sCompleted groups: %d%s\n' \
        "$GREEN" "${#INSTALLED_GROUPS[@]}" "$RESET"

    for group in "${INSTALLED_GROUPS[@]}"; do
        printf '  + %s\n' "$group"
    done

    printf '\n%sSkipped groups: %d%s\n' \
        "$YELLOW" "${#SKIPPED_GROUPS[@]}" "$RESET"

    for group in "${SKIPPED_GROUPS[@]}"; do
        printf '  - %s\n' "$group"
    done

    printf '\n%sFailed groups: %d%s\n' \
        "$RED" "${#FAILED_GROUPS[@]}" "$RESET"

    for group in "${FAILED_GROUPS[@]}"; do
        printf '  ! %s\n' "$group"
    done

    printf '\n'
}

install_group() {
    local name="$1"
    shift

    local packages=("$@")
    local answer

    section "$name"

    printf '%sPackages (%d):%s\n\n' \
        "$BOLD" "${#packages[@]}" "$RESET"

    printf '  %s\n' "${packages[@]}" | column

    printf '\n'

    if [[ "$INSTALL_ALL" == true ]]; then
        info "Automatically installing group."
    else
        while true; do
            printf '%sInstall this group? [Y/n/a/q]: %s' \
                "$YELLOW" "$RESET"

            if ! read -r answer; then
                summary
                exit 1
            fi

            case "${answer,,}" in
                ""|y|yes)
                    break
                    ;;
                n|no)
                    warning "Skipping $name."
                    SKIPPED_GROUPS+=("$name")
                    return 0
                    ;;
                a|all)
                    INSTALL_ALL=true
                    break
                    ;;
                q|quit)
                    warning "Installation cancelled."
                    summary
                    exit 0
                    ;;
                *)
                    warning "Please answer y, n, a or q."
                    ;;
            esac
        done
    fi

    if paru --needed --noconfirm -S "${packages[@]}"; then
        success "$name completed."
        INSTALLED_GROUPS+=("$name")
    else
        error "Installation failed: $name"
        FAILED_GROUPS+=("$name")

        if ! confirm "Continue with the remaining groups?"; then
            summary
            exit 1
        fi
    fi
}

# ============================================================
# Initial checks
# ============================================================

section "Arch Linux bootstrap"

if (( EUID == 0 )); then
    error "Run this script as a regular user, not as root."
    exit 1
fi

if ! command -v pacman &>/dev/null; then
    error "This script requires Arch Linux or an Arch-based distribution."
    exit 1
fi

printf '%sInstallation options:%s\n' "$BOLD" "$RESET"
printf '  y  Install group (default)\n'
printf '  n  Skip group\n'
printf '  a  Install this and all remaining package groups\n'
printf '  q  Quit installation\n\n'

if ! confirm "Start bootstrap?"; then
    exit 0
fi

# Obtain sudo credentials
sudo -v

# ============================================================
# Base system
# ============================================================

section "Base system and prerequisites"

sudo pacman --needed --noconfirm -S \
    git base-devel xdg-user-dirs util-linux

xdg-user-dirs-update

success "Base prerequisites installed."

# ============================================================
# Install paru
# ============================================================

section "AUR helper"

if ! command -v paru &>/dev/null; then
    info "paru not found, installing..."

    (
        build_dir="$(mktemp -d)"
        trap 'rm -rf -- "$build_dir"' EXIT

        git clone https://aur.archlinux.org/paru.git \
            "$build_dir/paru"

        cd "$build_dir/paru"
        makepkg --syncdeps --install --needed --noconfirm
    )

    success "paru installed."
else
    success "paru is already installed."
fi

# ============================================================
# Package groups
# ============================================================

install_group "Shell and prompt" \
    zsh starship \
    zsh-syntax-highlighting \
    zsh-autosuggestions \
    zsh-history-substring-search \
    z zoxide

install_group "Core command-line utilities" \
    moreutils jq calc ripgrep entr fzf fd \
    advcp bat exa rsync man mailcap run-mailcap \
    inotify-tools unarchiver

install_group "System monitoring and information" \
    btop fastfetch ncdu sysstat procs dust

install_group "Development tools and editors" \
    neovim python-uv tokei git-delta \
    stylua prettier marksman python-watchdog

install_group "Terminal emulator" \
    kitty

install_group "File managers and file previews" \
    nnn lf yazi ctpv \
    ffmpegthumbnailer poppler

install_group "Hyprland and Wayland desktop environment" \
    hyprland hyprpaper hyprtoolkit hyprwire \
    hyprlock hypridle hyprpolkitagent hyprshot \
    hyprland-protocols hyprpicker \
    xdg-desktop-portal-hyprland \
    uwsm

install_group "Umbriel and Noctalia" \
    umbriel noctalia luciole

install_group "X11 desktop and window management" \
    slock xclip numlockx xdotool \
    xorg-xinput xdo mons wmfocus \
    autotiling kbdd hsetroot maim xob

install_group "Desktop utilities and hardware control" \
    udiskie brightnessctl

install_group "Desktop appearance and themes" \
    lxappearance adapta-gtk-theme arc-gtk-theme \
    python-pywal

install_group "Image viewers and terminal graphics" \
    feh imv nsxiv \
    viu chafa libcaca

install_group "PDF and document viewers" \
    mupdf mupdf-tools zathura

install_group "Audio infrastructure and volume control" \
    pipewire pipewire-pulse pipewire-alsa \
    pavucontrol pulsemixer pamixer python-pulsectl

install_group "Music playback and visualization" \
    mpd mpc rmpc mpdris2 mpd-mpris \
    playerctl cava

install_group "Video playback and multimedia codecs" \
    mpv mpv-mpris ffmpeg youtube-dl \
    gst-plugins-{base,good,bad,ugly} gst-libav

install_group "Networking and internet" \
    net-tools openvpn tor w3m

install_group "Email" \
    thunderbird

install_group "Password management and authentication" \
    keychain gopass gopass-jsonapi

install_group "Fonts" \
    inter-font otf-monaspace-nerdfonts \
    ttf-space-mono-nerd noto-fonts-emoji

install_group "Fun and entertainment" \
    rpg-cli figlet cowsay lolcat \
    fortune-mod \
    fortune-mod-question-answer-jokes \
    fortune-mod-archlinux \
    fortune-mod-montypython

# ============================================================
# Services
# ============================================================

section "Systemd services"

enable_service() {
    local scope="$1"
    local service="$2"
    local cmd=(systemctl)

    if [[ "$scope" == "user" ]]; then
        cmd+=(--user)
    fi

    if ! "${cmd[@]}" cat "$service" &>/dev/null; then
        warning "$service is not available, skipping."
        return 0
    fi

    if confirm "Enable and start $service ($scope)"; then
        if [[ "$scope" == "system" ]]; then
            cmd=(sudo "${cmd[@]}")
        fi

        if "${cmd[@]}" enable --now "$service"; then
            success "$service enabled."
        else
            error "Could not enable $service."
        fi
    fi
}

enable_service system tor.service
enable_service user hyprpaper.service
enable_service user mpd-mpris.service

# ============================================================
# Post-installation configuration
# ============================================================

section "Post-installation configuration"

# Link vim to nvim
if command -v nvim &>/dev/null; then
    if ! command -v vim &>/dev/null; then
        if confirm "Create a vim symlink pointing to nvim"; then
            sudo install -d /usr/local/bin
            sudo ln -s "$(command -v nvim)" /usr/local/bin/vim
            success "Vim symlink created."
        fi
    else
        info "vim is already available."
    fi
fi

# Set default shell
if command -v zsh &>/dev/null; then
    current_shell="$(getent passwd "$(id -un)" | cut -d: -f7)"
    zsh_path="$(command -v zsh)"

    if [[ "$current_shell" != "$zsh_path" ]]; then
        if confirm "Set zsh as the default login shell"; then
            if chsh -s "$zsh_path"; then
                success "Default shell changed to zsh."
                info "Log out and back in to apply the change."
            else
                error "Could not change the default shell."
            fi
        fi
    fi
fi

# ============================================================
# Summary
# ============================================================

summary

if (( ${#FAILED_GROUPS[@]} > 0 )); then
    warning "Bootstrap completed with package installation errors."
    exit 1
fi

success "Bootstrap completed."
