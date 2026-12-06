#!/usr/bin/env bash
# SweetPotato — Swirl theme installer for Arch-based distros
# Compositor: swirl (https://github.com/visnudeva/swirl). Tools: stock swaybar/swaymsg/swaynag.
# Colors: #a73b50 (potato red) · #f79b29 (potato orange)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKGROUNDS_DIR="${SCRIPT_DIR}/backgrounds"
WALLPAPER_DEFAULT="SpoNeon.png"
WALLPAPER_DST_DIR="${HOME}/.local/share/backgrounds"
WALLPAPER_DST="${WALLPAPER_DST_DIR}/${WALLPAPER_DEFAULT}"

RED='\033[0;31m'
ORANGE='\033[0;33m'
GREEN='\033[0;32m'
NC='\033[0m'

info()  { echo -e "${ORANGE}[*]${NC} $*"; }
ok()    { echo -e "${GREEN}[+]${NC} $*"; }
warn()  { echo -e "${RED}[!]${NC} $*"; }

need_cmd() {
  command -v "$1" >/dev/null 2>&1
}

# ----------------------------------------
# Official-repo packages (sway for swaybar/swaymsg/swaynag; swirl is separate)
# ----------------------------------------
PACMAN_PKGS=(
  # tooling only — bar/IPC/nag from sway package; compositor is swirl (sway.desktop removed)
  sway
  swaybg
  swayidle
  swaylock
  lua
  # apps / tools used by config
  foot
  fish
  wmenu
  j4-dmenu-desktop
  jq
  grim
  slurp
  wf-recorder
  wl-clipboard
  thunar
  thunar-volman
  thunar-archive-plugin
  gvfs
  gvfs-mtp
  gvfs-smb
  nwg-look
  geany
  galculator
  gnome-disk-utility
  # media / creative
  swayimg
  mpv
  mpv-mpris
  yt-dlp
  ffmpeg
  mupdf
  gimp
  guvcview
  unzip
  zip
  7zip
  hunspell
  hunspell-en_us
  hunspell-fr-revised
  # audio / portals
  pipewire
  pipewire-pulse
  wireplumber
  pavucontrol
  xdg-desktop-portal
  xdg-desktop-portal-wlr
  xdg-desktop-portal-gtk
  bubblewrap
  # hardware helpers
  brightnessctl
  playerctl
  # networking / bluetooth (potato daily drivers)
  networkmanager
  network-manager-applet
  networkmanager-dmenu
  blueman
  bluez
  bluez-utils
  power-profiles-daemon
  # desktop essentials often forgotten on Wayland
  mako
  udiskie
  file-roller
  xdg-user-dirs
  qt6-wayland
  btop
  cliphist
  # AUR workflow deps (yay/shelly/localsend themselves installed below via yay)
  git
  fzf
  github-cli
  wget
  python
  pacman-contrib
  # theming / fonts / icons / gtk
  gtk3
  gtk4
  gnome-themes-extra
  papirus-icon-theme
  capitaine-cursors
  xsettingsd
  xfconf
  dconf
  noto-fonts
  noto-fonts-emoji
  # session helpers
  xorg-xwayland
  polkit-gnome
  xfce-polkit
  wireless_tools
  libnotify
  fastfetch
  chafa
  imagemagick
  # TUI login
  ly
)

echo
echo -e "${RED}  SweetPotato${NC} ${ORANGE}installer${NC}"
echo "  Lightweight Swirl theme for Arch-based systems"
echo

# ----------------------------------------
# Privilege helper
# ----------------------------------------
SUDO=""
if [[ "${EUID}" -ne 0 ]]; then
  if need_cmd sudo; then
    SUDO="sudo"
  else
    warn "Need root or sudo to install packages."
    exit 1
  fi
fi

# ----------------------------------------
# Install pacman packages
# ----------------------------------------
info "Installing packages with pacman..."

# Do not pull sway if swayfx (or another provider) already satisfies it
INSTALL_PKGS=()
for pkg in "${PACMAN_PKGS[@]}"; do
  if [[ "${pkg}" == "sway" ]] && pacman -Q sway >/dev/null 2>&1; then
    info "sway already present ($(pacman -Q sway)) — keeping for swaybar/swaymsg/swaynag"
    continue
  fi
  if pacman -Q "${pkg}" >/dev/null 2>&1; then
    continue
  fi
  INSTALL_PKGS+=("${pkg}")
done

if ((${#INSTALL_PKGS[@]})); then
  ${SUDO} pacman -S --needed --noconfirm "${INSTALL_PKGS[@]}"
  ok "Pacman packages installed"
else
  ok "All pacman packages already installed"
fi

# ----------------------------------------
# AUR: yay + Brave Origin + Shelly + LocalSend (no Flatpak/Bazaar)
# ----------------------------------------
install_aur_apps() {
  if ! need_cmd yay; then
    info "Bootstrap yay-bin from AUR..."
    local tmp
    tmp="$(mktemp -d)"
    if git clone --depth 1 https://aur.archlinux.org/yay-bin.git "${tmp}/yay-bin" \
      && (cd "${tmp}/yay-bin" && makepkg -si --noconfirm); then
      ok "yay installed"
    else
      warn "Could not install yay — skip AUR apps (install yay manually, then: yay -S brave-origin-bin shelly-bin localsend-bin)"
      rm -rf "${tmp}"
      return 0
    fi
    rm -rf "${tmp}"
  fi
  info "Installing Brave Origin + Shelly + LocalSend from AUR..."
  # shelly-bin: prebuilt; source shelly needs zig>=0.16
  # brave-origin-bin: default Mod+w browser (Firefox stays optional if already installed)
  yay -S --needed --noconfirm brave-origin-bin shelly-bin localsend-bin || {
    warn "AUR install incomplete — try: yay -S brave-origin-bin shelly-bin localsend-bin"
    return 0
  }
  ok "AUR apps ready (Brave Origin + Shelly + LocalSend; yay for AUR)"
}
install_aur_apps

# ----------------------------------------
# Spore — web radio + local music (https://github.com/visnudeva/spore)
# ----------------------------------------
install_spore() {
  if command -v spore >/dev/null 2>&1; then
    ok "spore already installed"
    return 0
  fi
  if ! need_cmd go; then
    warn "spore not installed — install go, then: git clone https://github.com/visnudeva/spore && cd spore && go build -o spore ./cmd/spore"
    return 0
  fi
  info "Building spore from GitHub..."
  local tmp
  tmp="$(mktemp -d)"
  if ! git clone --depth 1 https://github.com/visnudeva/spore.git "${tmp}/spore"; then
    warn "spore clone failed"
    rm -rf "${tmp}"
    return 0
  fi
  if ! (cd "${tmp}/spore" && go build -trimpath -ldflags='-s -w' -o spore ./cmd/spore); then
    warn "spore build failed"
    rm -rf "${tmp}"
    return 0
  fi
  ${SUDO} install -Dm755 "${tmp}/spore/spore" /usr/local/bin/spore
  if [[ -f "${tmp}/spore/Logo.png" ]]; then
    ${SUDO} install -Dm644 "${tmp}/spore/Logo.png" /usr/share/pixmaps/spore.png
    ${SUDO} install -Dm644 "${tmp}/spore/Logo.png" /usr/share/icons/hicolor/256x256/apps/spore.png
  fi
  mkdir -p "${HOME}/.local/share/applications"
  cat >"${HOME}/.local/share/applications/spore.desktop" <<'EOF'
[Desktop Entry]
Name=Spore
GenericName=Music player
Comment=Web radio and local music player with visualizers
Exec=foot -e spore
TryExec=foot
Icon=spore
Type=Application
Categories=Audio;Player;Music;
Keywords=radio;music;mp3;flac;player;terminal;tui;spore;
Terminal=false
StartupNotify=true
EOF
  rm -rf "${tmp}"
  ok "spore installed (launch: foot -e spore or Mod+Space → Spore)"
}
install_spore

# ----------------------------------------
# tuber — light BitTorrent TUI (https://github.com/visnudeva/tuber)
# ----------------------------------------
install_tuber() {
  if command -v tuber >/dev/null 2>&1; then
    ok "tuber already installed"
    return 0
  fi
  if ! need_cmd go; then
    warn "tuber not installed — install go, then: git clone https://github.com/visnudeva/tuber && cd tuber && go build -o tuber ./cmd/tuber"
    return 0
  fi
  info "Building tuber from GitHub..."
  local tmp
  tmp="$(mktemp -d)"
  if ! git clone --depth 1 https://github.com/visnudeva/tuber.git "${tmp}/tuber"; then
    warn "tuber clone failed"
    rm -rf "${tmp}"
    return 0
  fi
  if ! (cd "${tmp}/tuber" && go build -trimpath -ldflags='-s -w' -o tuber ./cmd/tuber); then
    warn "tuber build failed"
    rm -rf "${tmp}"
    return 0
  fi
  ${SUDO} install -Dm755 "${tmp}/tuber/tuber" /usr/local/bin/tuber
  if [[ -f "${tmp}/tuber/packaging/tuber-open" ]]; then
    ${SUDO} install -Dm755 "${tmp}/tuber/packaging/tuber-open" /usr/local/bin/tuber-open
  fi
  if [[ -f "${tmp}/tuber/assets/tuber.png" ]]; then
    ${SUDO} install -Dm644 "${tmp}/tuber/assets/tuber.png" /usr/share/pixmaps/tuber.png
    ${SUDO} install -Dm644 "${tmp}/tuber/assets/tuber.png" /usr/share/icons/hicolor/256x256/apps/tuber.png
  fi
  mkdir -p "${HOME}/.local/share/applications"
  cat >"${HOME}/.local/share/applications/tuber.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=tuber
GenericName=BitTorrent Client
Comment=Light terminal BitTorrent client
Exec=tuber-open %U
TryExec=tuber
Icon=tuber
Terminal=false
Categories=Network;FileTransfer;P2P;
MimeType=x-scheme-handler/magnet;application/x-bittorrent;
Keywords=torrent;magnet;bittorrent;download;
StartupNotify=false
EOF
  if command -v xdg-mime >/dev/null 2>&1; then
    xdg-mime default tuber.desktop x-scheme-handler/magnet 2>/dev/null || true
    xdg-mime default tuber.desktop application/x-bittorrent 2>/dev/null || true
  fi
  rm -rf "${tmp}"
  ok "tuber installed (launch: foot -e tuber or Mod+t)"
}
install_tuber

# ----------------------------------------
# Swirl compositor (not in official repos)
# ----------------------------------------
install_swirl() {
  if need_cmd swirl || [[ -x /usr/bin/swirl ]] || [[ -x /usr/local/bin/swirl ]]; then
    ok "swirl already installed ($(command -v swirl 2>/dev/null || echo /usr/local/bin/swirl))"
    return 0
  fi
  if pacman -Ss '^swirl$' 2>/dev/null | grep -q '^[^ ]*/swirl '; then
    info "Installing swirl from pacman..."
    ${SUDO} pacman -S --needed --noconfirm swirl
    ok "swirl package installed"
    return 0
  fi
  info "Building swirl from source into /usr/local..."
  local build_dir="${TMPDIR:-/tmp}/sweetpotato-swirl-build"
  ${SUDO} pacman -S --needed --noconfirm meson ninja gcc pkgconf wayland-protocols \
    wlroots json-c pango cairo gdk-pixbuf2 pcre2 libevdev lua scdoc 2>/dev/null || true
  rm -rf "${build_dir}"
  git clone --depth 1 https://github.com/visnudeva/swirl.git "${build_dir}/src"
  meson setup "${build_dir}/build" "${build_dir}/src" \
    --prefix=/usr/local \
    -D sd-bus-provider=libsystemd \
    -D werror=false \
    -D b_ndebug=true \
    -D scrollbar=false \
    -D scrollnag=false \
    -D swaymsg=false
  ninja -C "${build_dir}/build"
  ${SUDO} ninja -C "${build_dir}/build" install
  ${SUDO} mkdir -p /usr/local/share/wayland-sessions
  ${SUDO} install -Dm644 "${SCRIPT_DIR}/wayland-sessions/swirl.desktop" \
    /usr/local/share/wayland-sessions/swirl.desktop
  rm -rf "${build_dir}"
  ok "swirl installed to /usr/local"
}
install_swirl

# ----------------------------------------
# Deploy configs
# ----------------------------------------
info "Deploying SweetPotato configs..."

# Swirl prefers ~/.config/sway/config if that file exists — migrate then drop it.
if [[ -d "${HOME}/.config/sway" && ! -L "${HOME}/.config/sway" ]]; then
  mkdir -p "${HOME}/.config/swirl"
  if [[ -f "${HOME}/.config/sway/wallpaper.conf" && ! -f "${HOME}/.config/swirl/wallpaper.conf" ]]; then
    cp -f "${HOME}/.config/sway/wallpaper.conf" "${HOME}/.config/swirl/wallpaper.conf"
  fi
  rm -rf "${HOME}/.config/sway"
  ok "Moved compositor config to ~/.config/swirl (removed leftover ~/.config/sway)"
fi
rm -f "${HOME}/.config/sway" 2>/dev/null || true

mkdir -p \
  "${HOME}/.config/swirl/scripts" \
  "${HOME}/.config/swaylock" \
  "${HOME}/.config/foot" \
  "${HOME}/.config/fastfetch" \
  "${HOME}/.config/gtk-3.0" \
  "${HOME}/.config/gtk-4.0" \
  "${HOME}/.config/xsettingsd" \
  "${HOME}/.config/mako" \
  "${HOME}/.config/networkmanager-dmenu" \
  "${HOME}/.themes" \
  "${HOME}/.local/share/backgrounds" \
  "${HOME}/Desktop" \
  "${HOME}/Documents" \
  "${HOME}/Downloads" \
  "${HOME}/Music" \
  "${HOME}/Pictures/Screenshots" \
  "${HOME}/Videos" \
  "${HOME}/Templates" \
  "${HOME}/Public" \
  "${HOME}/Projects"
# Thunar Places reads ~/.config/user-dirs.dirs (Swirl never hits the systemd unit).
if command -v xdg-user-dirs-update >/dev/null 2>&1; then
  xdg-user-dirs-update 2>/dev/null || true
fi

# Wallpapers (default SpoNeon + extras for Mod+Ctrl+w)
mkdir -p "${WALLPAPER_DST_DIR}"
if [[ -d "${BACKGROUNDS_DIR}" ]]; then
  cp -f "${BACKGROUNDS_DIR}/"*.png "${WALLPAPER_DST_DIR}/"
  if [[ -d /usr/share/backgrounds/sway ]]; then
    ${SUDO} cp -f "${BACKGROUNDS_DIR}/"*.png /usr/share/backgrounds/sway/ || true
  fi
  ok "Wallpapers installed (default: ${WALLPAPER_DEFAULT})"
elif [[ -f "${SCRIPT_DIR}/SweetPotato.png" ]]; then
  cp -f "${SCRIPT_DIR}/SweetPotato.png" "${WALLPAPER_DST_DIR}/SweetPotato.png"
  WALLPAPER_DST="${WALLPAPER_DST_DIR}/SweetPotato.png"
  ok "Wallpaper installed (legacy SweetPotato.png)"
else
  warn "No wallpapers found in ${BACKGROUNDS_DIR}"
fi

cp -f "${SCRIPT_DIR}/swirl/config" "${HOME}/.config/swirl/config"
rm -f "${HOME}/.config/swirl/config-fr" "${HOME}/.config/swirl/config-us"
cp -f "${SCRIPT_DIR}/swirl/scripts/status.sh" "${HOME}/.config/swirl/scripts/status.sh"
cp -f "${SCRIPT_DIR}/swirl/scripts/tray-mode.sh" "${HOME}/.config/swirl/scripts/tray-mode.sh"
rm -f "${HOME}/.config/swirl/scripts/status-detail.sh" \
  "${HOME}/.config/sweetpotatos/status-detail"
cp -f "${SCRIPT_DIR}/swirl/scripts/spo_ui.py" "${HOME}/.config/swirl/scripts/spo_ui.py"
cp -f "${SCRIPT_DIR}/swirl/scripts/apply-theme.sh" "${HOME}/.config/swirl/scripts/apply-theme.sh"
cp -f "${SCRIPT_DIR}/swirl/scripts/volume.sh" "${HOME}/.config/swirl/scripts/volume.sh"
cp -f "${SCRIPT_DIR}/swirl/scripts/brightness.sh" "${HOME}/.config/swirl/scripts/brightness.sh"
cp -f "${SCRIPT_DIR}/swirl/scripts/smart-brightness.sh" "${HOME}/.config/swirl/scripts/smart-brightness.sh"
cp -f "${SCRIPT_DIR}/swirl/scripts/smart-brightness-lib.py" "${HOME}/.config/swirl/scripts/smart-brightness-lib.py"
cp -f "${SCRIPT_DIR}/swirl/scripts/media.sh" "${HOME}/.config/swirl/scripts/media.sh"
cp -f "${SCRIPT_DIR}/swirl/scripts/applauncher.sh" "${HOME}/.config/swirl/scripts/applauncher.sh"
cp -f "${SCRIPT_DIR}/swirl/scripts/wallpaper.sh" "${HOME}/.config/swirl/scripts/wallpaper.sh"
cp -f "${SCRIPT_DIR}/swirl/scripts/record.sh" "${HOME}/.config/swirl/scripts/record.sh"
cp -f "${SCRIPT_DIR}/swirl/scripts/screenshot.sh" "${HOME}/.config/swirl/scripts/screenshot.sh"
cp -f "${SCRIPT_DIR}/swirl/scripts/ensure-wallpaper.sh" "${HOME}/.config/swirl/scripts/ensure-wallpaper.sh"
cp -f "${SCRIPT_DIR}/swirl/scripts/caffeine.sh" "${HOME}/.config/swirl/scripts/caffeine.sh"
cp -f "${SCRIPT_DIR}/swirl/scripts/poweroff.sh" "${HOME}/.config/swirl/scripts/poweroff.sh"
cp -f "${SCRIPT_DIR}/swirl/scripts/suspend.sh" "${HOME}/.config/swirl/scripts/suspend.sh"
cp -f "${SCRIPT_DIR}/swirl/scripts/tips.sh" "${HOME}/.config/swirl/scripts/tips.sh"
cp -f "${SCRIPT_DIR}/swirl/scripts/cheatsheet.sh" "${HOME}/.config/swirl/scripts/cheatsheet.sh"
cp -f "${SCRIPT_DIR}/swirl/scripts/cheatsheet.py" "${HOME}/.config/swirl/scripts/cheatsheet.py"
cp -f "${SCRIPT_DIR}/swirl/cheatsheet.txt" "${HOME}/.config/swirl/cheatsheet.txt"
cp -f "${SCRIPT_DIR}/swirl/scripts/hot-corner.sh" "${HOME}/.config/swirl/scripts/hot-corner.sh"
# wall-mode.sh is lab-only (sweetpotatos-update --wall); do not install by default.
rm -f "${HOME}/.config/swirl/scripts/wall-mode.sh"
cp -f "${SCRIPT_DIR}/swirl/scripts/settings.py" "${HOME}/.config/swirl/scripts/settings.py"
cp -f "${SCRIPT_DIR}/swirl/scripts/hue.py" "${HOME}/.config/swirl/scripts/hue.py"
cp -f "${SCRIPT_DIR}/swirl/scripts/autotile.lua" "${HOME}/.config/swirl/scripts/autotile.lua"
cp -f "${SCRIPT_DIR}/swirl/scripts/autotile_lib.lua" "${HOME}/.config/swirl/scripts/autotile_lib.lua"
# User keybind/config overrides — seed once; never clobber on reinstall.
mkdir -p "${HOME}/.config/swirl/config.d"
if [[ ! -f "${HOME}/.config/swirl/config.d/user" ]]; then
  cp -f "${SCRIPT_DIR}/swirl/config.d/user" "${HOME}/.config/swirl/config.d/user"
fi
chmod +x \
  "${HOME}/.config/swirl/scripts/status.sh" \
  "${HOME}/.config/swirl/scripts/tray-mode.sh" \
  "${HOME}/.config/swirl/scripts/spo_ui.py" \
  "${HOME}/.config/swirl/scripts/apply-theme.sh" \
  "${HOME}/.config/swirl/scripts/volume.sh" \
  "${HOME}/.config/swirl/scripts/brightness.sh" \
  "${HOME}/.config/swirl/scripts/smart-brightness.sh" \
  "${HOME}/.config/swirl/scripts/smart-brightness-lib.py" \
  "${HOME}/.config/swirl/scripts/media.sh" \
  "${HOME}/.config/swirl/scripts/applauncher.sh" \
  "${HOME}/.config/swirl/scripts/wallpaper.sh" \
  "${HOME}/.config/swirl/scripts/record.sh" \
  "${HOME}/.config/swirl/scripts/screenshot.sh" \
  "${HOME}/.config/swirl/scripts/ensure-wallpaper.sh" \
  "${HOME}/.config/swirl/scripts/caffeine.sh" \
  "${HOME}/.config/swirl/scripts/poweroff.sh" \
  "${HOME}/.config/swirl/scripts/suspend.sh" \
  "${HOME}/.config/swirl/scripts/tips.sh" \
  "${HOME}/.config/swirl/scripts/cheatsheet.sh" \
  "${HOME}/.config/swirl/scripts/cheatsheet.py" \
  "${HOME}/.config/swirl/scripts/hot-corner.sh" \
  "${HOME}/.config/swirl/scripts/settings.py" \
  "${HOME}/.config/swirl/scripts/hue.py"
# Persist wallpaper choice (include file must exist for sway)
if [[ ! -f "${HOME}/.config/swirl/wallpaper.conf" ]]; then
  printf 'output * bg "%s" fill\n' "${WALLPAPER_DST}" \
    > "${HOME}/.config/swirl/wallpaper.conf"
fi
ok "Swirl config (${KB_LAYOUT}) installed (~/.config/swirl)"

# Swaylock — plain dark grey, large indicator (no background image)
cp -f "${SCRIPT_DIR}/swaylock/config" "${HOME}/.config/swaylock/config"
ok "Swaylock themed"

# Portals — FileChooser via gtk (Firefox Save As); capture via wlr
mkdir -p "${HOME}/.config/xdg-desktop-portal"
cp -f "${SCRIPT_DIR}/xdg-desktop-portal/sway-portals.conf" \
  "${HOME}/.config/xdg-desktop-portal/sway-portals.conf"
cp -f "${SCRIPT_DIR}/xdg-desktop-portal/sway-portals.conf" \
  "${HOME}/.config/xdg-desktop-portal/wlroots-portals.conf"
cp -f "${SCRIPT_DIR}/xdg-desktop-portal/sway-portals.conf" \
  "${HOME}/.config/xdg-desktop-portal/swayfx-portals.conf"
cp -f "${SCRIPT_DIR}/xdg-desktop-portal/sway-portals.conf" \
  "${HOME}/.config/xdg-desktop-portal/portals.conf"
ok "xdg-desktop-portal FileChooser routed to gtk"

# Portal-gtk needs a real PATH (broken session PATH → bwrap/glycin crash → Firefox Save As dead)
mkdir -p "${HOME}/.config/systemd/user/xdg-desktop-portal-gtk.service.d"
cp -f "${SCRIPT_DIR}/systemd/user/xdg-desktop-portal-gtk.service.d/override.conf" \
  "${HOME}/.config/systemd/user/xdg-desktop-portal-gtk.service.d/override.conf"
systemctl --user daemon-reload 2>/dev/null || true
systemctl --user reset-failed xdg-desktop-portal-gtk 2>/dev/null || true
systemctl --user restart xdg-desktop-portal-gtk xdg-desktop-portal 2>/dev/null || true
ok "xdg-desktop-portal-gtk PATH fixed for file chooser"

# Firefox — prefer portal file picker
FF_PROF="$(find "${HOME}/.config/mozilla/firefox" "${HOME}/.mozilla/firefox" -maxdepth 1 -type d -name '*.default*' 2>/dev/null | head -1 || true)"
if [[ -n "${FF_PROF}" ]]; then
  cat > "${FF_PROF}/user.js" << 'EOF'
// SweetPotato — use XDG portal file picker (xdg-desktop-portal-gtk)
user_pref("widget.use-xdg-desktop-portal.file-picker", 1);
user_pref("widget.use-xdg-desktop-portal", 1);
EOF
  ok "Firefox portal file-picker prefs set"
fi


# Restore GTK CSD (close buttons) if a distro forced gtk-nocsd in /etc/environment
mkdir -p "${HOME}/.config/environment.d" "${HOME}/.local/bin"
sed "s|%HOME%|${HOME}|g" \
  "${SCRIPT_DIR}/environment.d/90-sweetpotato-csd.conf" \
  > "${HOME}/.config/environment.d/90-sweetpotato-csd.conf"
cp -f "${SCRIPT_DIR}/bin/swirl" "${HOME}/.local/bin/swirl"
chmod +x "${HOME}/.local/bin/swirl"
rm -f "${HOME}/.local/bin/sway"
mkdir -p "${HOME}/.local/share/wayland-sessions"
cp -f "${SCRIPT_DIR}/wayland-sessions/swirl.desktop" \
  "${HOME}/.local/share/wayland-sessions/swirl.desktop"
# Drop stock Sway session; Ly only lists curated Swirl
${SUDO} rm -f /usr/share/wayland-sessions/sway.desktop
${SUDO} mkdir -p /etc/ly/wayland-sessions
${SUDO} install -Dm644 "${SCRIPT_DIR}/ly/wayland-sessions/swirl.desktop" \
  /etc/ly/wayland-sessions/swirl.desktop
if [[ -f /usr/share/wayland-sessions/swirl.desktop ]]; then
  ${SUDO} install -Dm644 /usr/share/wayland-sessions/swirl.desktop \
    /etc/ly/wayland-sessions/swirl.desktop
fi
if [[ -f /etc/environment ]] && grep -q '^LD_PRELOAD=/usr/lib/libgtk-nocsd.so' /etc/environment; then
  ${SUDO} sed -i \
    's|^LD_PRELOAD=/usr/lib/libgtk-nocsd.so|# LD_PRELOAD=/usr/lib/libgtk-nocsd.so  # disabled by SweetPotato (close buttons)|' \
    /etc/environment || true
  ok "Disabled system gtk-nocsd in /etc/environment (re-login for close buttons)"
else
  ok "gtk-nocsd already disabled or absent"
fi
ok "CSD swirl wrapper installed (~/.local/bin/swirl)"


# Foot (default terminal)
cp -f "${SCRIPT_DIR}/foot/foot.ini" "${HOME}/.config/foot/foot.ini"
ok "Foot themed"

# Image viewer: tile like other windows, with Swirl's border
mkdir -p "${HOME}/.config/swayimg"
rm -f "${HOME}/.config/swayimg/config"
cp -f "${SCRIPT_DIR}/swayimg/init.lua" "${HOME}/.config/swayimg/init.lua"
ok "swayimg tiled window"

# Fastfetch — ASCII SPLogo (chafa/PNG needs cell pixel size; falls back to Arch otherwise)
mkdir -p "${HOME}/.config/fastfetch"
cp -f "${SCRIPT_DIR}/fastfetch/config.jsonc" "${HOME}/.config/fastfetch/config.jsonc"
cp -f "${SCRIPT_DIR}/fastfetch/SPLogo.png" "${HOME}/.config/fastfetch/SPLogo.png"
cp -f "${SCRIPT_DIR}/fastfetch/SPLogo.asc" "${HOME}/.config/fastfetch/SPLogo.asc"
${SUDO} install -Dm644 "${SCRIPT_DIR}/fastfetch/SPLogo.png" \
  /usr/local/share/sweetpotatos/SPLogo.png
${SUDO} install -Dm644 "${SCRIPT_DIR}/fastfetch/SPLogo.asc" \
  /usr/local/share/sweetpotatos/SPLogo.asc
ok "Fastfetch logo (SPLogo) installed"

# Lid close → suspend (logind)
${SUDO} install -Dm644 "${SCRIPT_DIR}/systemd/logind.conf.d/lid-sleep.conf" \
  /etc/systemd/logind.conf.d/50-sweetpotato-lid-sleep.conf
${SUDO} systemctl restart systemd-logind 2>/dev/null || true
ok "Lid close suspend enabled (logind)"

# Geany — potato editor scheme (replaces Arc blue accents)
mkdir -p "${HOME}/.config/geany/colorschemes"
cp -f "${SCRIPT_DIR}/geany/colorschemes/sweetpotato.conf" \
  "${HOME}/.config/geany/colorschemes/sweetpotato.conf"
if [[ -f "${HOME}/.config/geany/geany.conf" ]]; then
  if grep -q '^color_scheme=' "${HOME}/.config/geany/geany.conf"; then
    sed -i 's/^color_scheme=.*/color_scheme=sweetpotato.conf/' \
      "${HOME}/.config/geany/geany.conf"
  else
    printf '\ncolor_scheme=sweetpotato.conf\n' >> "${HOME}/.config/geany/geany.conf"
  fi
else
  mkdir -p "${HOME}/.config/geany"
  printf '[geany]\ncolor_scheme=sweetpotato.conf\n' > "${HOME}/.config/geany/geany.conf"
fi
ok "Geany SweetPotato color scheme installed"

# Mako notifications
cp -f "${SCRIPT_DIR}/mako/config" "${HOME}/.config/mako/config"
ok "Mako themed"

# Polkit — allow wheel to manage disks (gnome-disks ISO restore on Swirl)
${SUDO} install -Dm644 "${SCRIPT_DIR}/polkit/49-sweetpotato-udisks.rules" \
  /etc/polkit-1/rules.d/49-sweetpotato-udisks.rules
${SUDO} systemctl restart polkit 2>/dev/null || true
# Polkit agent (gnome preferred, xfce fallback — Archcraft / Sway)
mkdir -p "${HOME}/.config/systemd/user"
cp -f "${SCRIPT_DIR}/systemd/user/polkit-gnome-authentication-agent-1.service" \
  "${HOME}/.config/systemd/user/polkit-gnome-authentication-agent-1.service"
systemctl --user daemon-reload 2>/dev/null || true
systemctl --user enable --now polkit-gnome-authentication-agent-1.service 2>/dev/null || true
if ! id -nG "${USER}" 2>/dev/null | grep -qw wheel; then
  ${SUDO} usermod -aG wheel "${USER}" 2>/dev/null || true
  warn "Added ${USER} to wheel — re-login for disk permissions"
fi
ok "Polkit udisks rules installed (wheel can restore ISO to USB)"

# NetworkManager dmenu (Wi‑Fi menu — swaybar tray clicks are a no-op)
cp -f "${SCRIPT_DIR}/networkmanager-dmenu/config.ini" \
  "${HOME}/.config/networkmanager-dmenu/config.ini"
ok "networkmanager-dmenu themed (Mod+n)"

# GTK theme + settings
cp -a "${SCRIPT_DIR}/themes/SweetPotato" "${HOME}/.themes/"
cp -f "${SCRIPT_DIR}/gtk-3.0/settings.ini" "${HOME}/.config/gtk-3.0/settings.ini"
cp -f "${SCRIPT_DIR}/gtk-3.0/gtk.css" "${HOME}/.config/gtk-3.0/gtk.css"
cp -f "${SCRIPT_DIR}/gtk-4.0/settings.ini" "${HOME}/.config/gtk-4.0/settings.ini"
cp -f "${SCRIPT_DIR}/gtk-4.0/gtk.css" "${HOME}/.config/gtk-4.0/gtk.css"
cp -f "${SCRIPT_DIR}/xsettingsd/xsettingsd.conf" "${HOME}/.config/xsettingsd/xsettingsd.conf"
ok "GTK accents installed (base theme: Adwaita-dark + charcoal CSS)"

# Glycin SVG sandbox breaks Papirus icons on low-RAM / restricted bwrap setups
# (GTK then aborts and window chrome looks broken). Disable sandbox for SVG loaders.
mkdir -p "${HOME}/.local/share/glycin-loaders/2+/conf.d"
cp -f "${SCRIPT_DIR}/glycin-loaders/glycin-svg.conf" \
  "${HOME}/.local/share/glycin-loaders/2+/conf.d/glycin-svg.conf"
if [[ -d /usr/share/glycin-loaders/2+/conf.d ]]; then
  ${SUDO} cp -f "${SCRIPT_DIR}/glycin-loaders/glycin-svg.conf" \
    /usr/share/glycin-loaders/2+/conf.d/glycin-svg.conf || true
fi
ok "Glycin SVG loader configured for potato-friendly icon loading"

# Capitaine cursor name fallback (light / dark variants)
CURSOR_NAME="capitaine-cursors"
for candidate in capitaine-cursors capitaine-cursors-light; do
  if [[ -d "/usr/share/icons/${candidate}" ]] || [[ -d "${HOME}/.icons/${candidate}" ]]; then
    CURSOR_NAME="${candidate}"
    break
  fi
done
sed -i "s/^gtk-cursor-theme-name=.*/gtk-cursor-theme-name=${CURSOR_NAME}/" \
  "${HOME}/.config/gtk-3.0/settings.ini" \
  "${HOME}/.config/gtk-4.0/settings.ini"
sed -i "s/^Gtk\/CursorThemeName .*/Gtk\/CursorThemeName \"${CURSOR_NAME}\"/" \
  "${HOME}/.config/xsettingsd/xsettingsd.conf"
ok "Cursor theme: ${CURSOR_NAME}"
ok "Icons: Papirus-Dark (papirus-icon-theme)"

# Push theme into gsettings / xfconf / xsettingsd (Thunar reads these, not only settings.ini)
CURSOR="${CURSOR_NAME}" "${HOME}/.config/swirl/scripts/apply-theme.sh"
ok "Theme applied to gsettings, xfconf, and xsettingsd"

# Ly — TUI login screen (SweetPotato charcoal / potato red)
if pacman -Q ly >/dev/null 2>&1; then
  if [[ -f /etc/ly/config.ini ]] && [[ -f "${SCRIPT_DIR}/ly/config.ini" ]]; then
    ${SUDO} cp -f /etc/ly/config.ini /etc/ly/config.ini.bak.sweetpotato 2>/dev/null || true
    ${SUDO} cp -f "${SCRIPT_DIR}/ly/config.ini" /etc/ly/config.ini
    ok "Ly themed (charcoal + potato red)"
  fi
  ${SUDO} bash "${SCRIPT_DIR}/ly/apply-theme.sh" /etc/ly/config.ini
  ${SUDO} mkdir -p /etc/ly/wayland-sessions
  ${SUDO} install -Dm644 "${SCRIPT_DIR}/ly/wayland-sessions/swirl.desktop" \
    /etc/ly/wayland-sessions/swirl.desktop
  ${SUDO} rm -f /usr/share/wayland-sessions/sway.desktop
  # Enable Ly on tty2; disable SDDM if present (takes effect on next boot)
  if systemctl list-unit-files sddm.service >/dev/null 2>&1; then
    ${SUDO} systemctl disable sddm.service 2>/dev/null || true
  fi
  ${SUDO} systemctl enable ly@tty2.service 2>/dev/null || true
  ${SUDO} systemctl enable power-profiles-daemon.service 2>/dev/null || true
  ${SUDO} systemctl enable bluetooth.service 2>/dev/null || true
  ok "Ly enabled on tty2 — Swirl is the default session"
else
  warn "ly not installed — skip login screen setup"
fi

# Enable lingering pipewire user services if available
systemctl --user enable --now pipewire pipewire-pulse wireplumber 2>/dev/null || true

echo
ok "SweetPotato install complete."
echo
echo "  Reload swirl:  Mod+Shift+c"
echo "  Lock screen:   Mod+l"
echo "  App menu:      Mod+Space"
echo "  Login screen:  Ly (reboot after install) — Swirl is the default session"
echo
echo "  Re-login once so close buttons (CSD) and PATH fixes apply fully."
echo
