#!/usr/bin/env bash
#
# build-local-repo.sh — build your AUR package set into a local pacman repo
# for embedding in an offline-installable archiso image.
#
#   ./build-local-repo.sh setup     # one-time: create the repo + chroot config
#   ./build-local-repo.sh build     # build every package below into the repo
#   ./build-local-repo.sh refresh   # rebuild anything out-of-date vs upstream AUR
#
# Requires: aurutils, devtools, base-devel.
# Run as your normal user (NOT root); it sudo's only where needed.
#
# NOTE: this is a scaffold to run on hyprxps first. The one version-sensitive
# spot is the chroot pacman config (see do_setup) — verify against `man aur-build`
# for your installed aurutils version before trusting the first unattended run.

set -euo pipefail

# ---------------------------------------------------------------------------
# CONFIG — edit these
# ---------------------------------------------------------------------------
REPO_NAME="tenebra"                         # repo / pacman section name (TenebraOS)
REPO_DIR="/var/cache/aurutils/${REPO_NAME}" # where built packages + .db live
SIGN=1                                      # 1 = GPG-sign packages + db
GPG_KEY="packaging@tenebraos.org"                # key id/email, required if SIGN=1
export GNUPGHOME="$HOME/Projects/TenebraOS/TenebraRepo/signing/gnupg"

# Your AUR set (no -debug entries; transitive AUR deps resolve automatically).
PACKAGES=(
  grimblast-git
  joplin-bin
  limine-mkinitcpio-hook
  limine-snapper-sync
  linux-wallpaperengine-git
  noctalia-qs
  noctalia-shell
  onlyoffice-bin
  papirus-folders
  plexamp-bin
  floorp-bin
  yay
)

# Official packages staged into the repo for OFFLINE install — enough to boot a
# working, themed, connectable TenebraOS desktop before the machine has internet.
# (floorp-bin, noctalia-shell/-qs are AUR and already covered by PACKAGES above.)
OFFLINE_PKGS=(
  libayatana-appindicator
  discord
  steam
  discord
  steam
  spotify-launcher
  obsidian
  # session glue: a bootable, themed Hyprland session
  hyprland hyprlock hypridle
  xdg-desktop-portal-hyprland xdg-desktop-portal-gtk hyprpolkitagent
  qt5-wayland qt6-wayland xorg-xwayland
  pipewire pipewire-pulse pipewire-alsa pipewire-jack wireplumber
  greetd greetd-tuigreet # greeter (chose greetd over sddm — swap if you prefer)

  # networking: staged so it installs offline -> you can connect to trigger deferred install
  networkmanager

  # driver superset — detect-hardware.sh installs/configures the right stack offline
  mesa vulkan-intel intel-media-driver vulkan-radeon
  nvidia-open-dkms nvidia-utils lib32-nvidia-utils egl-wayland libva-nvidia-driver
  nvidia-prime
  intel-ucode amd-ucode
  linux-headers dkms    # to build the nvidia DKMS module at install time
  power-profiles-daemon # laptop power (detector enables it on laptops)

  # fonts: Noto for universal text coverage ("no tofu") + a Nerd Font for icon glyphs
  noto-fonts noto-fonts-cjk noto-fonts-emoji
  ttf-jetbrains-mono-nerd

  # core desktop: terminal, shell, file manager, editor, tooling
  kitty fish nautilus neovim git base-devel

  # desktop utilities + theming the bar/config depend on (must be offline too)
  btop cava fastfetch cliphist playerctl wlsunset
  nwg-look papirus-icon-theme gnome-themes-extra adw-gtk-theme
  chafa pacman-contrib mesa-utils ddcutil imv zram-generator

  # bootloader + snapshots (Limine, like Omarchy — AUR hooks are in PACKAGES above)
  limine snapper

  # bluetooth + audio/screencast firmware
  bluez bluez-utils sof-firmware gst-plugin-pipewire

  docker xdg-user-dirs plocate plymouth
  nftables
)

# Passing --database makes aurutils use /etc/aurutils/pacman-<repo>.conf for the chroot.
AUR_PACMAN_CONF="/etc/aurutils/pacman-${REPO_NAME}.conf"

# ---------------------------------------------------------------------------
# shared flags
# ---------------------------------------------------------------------------
sync_flags=(--chroot --no-view --noconfirm --database="${REPO_NAME}")
if [[ "${SIGN}" == "1" ]]; then
  [[ -z "${GPG_KEY}" ]] && {
    echo "SIGN=1 but GPG_KEY is empty" >&2
    exit 1
  }
  sync_flags+=(--sign)
  export GPGKEY="${GPG_KEY}"
fi

# ---------------------------------------------------------------------------
do_setup() {
  echo ">> creating local repo at ${REPO_DIR}"
  sudo install -d -o "${USER}" "${REPO_DIR}"

  # Initialise an empty db so pacman recognises the repo before the first build.
  if [[ ! -e "${REPO_DIR}/${REPO_NAME}.db.tar.zst" ]]; then
    repo-add "${REPO_DIR}/${REPO_NAME}.db.tar.zst"
  fi

  echo ">> ensuring [${REPO_NAME}] is in /etc/pacman.conf"
  if ! grep -q "^\[${REPO_NAME}\]" /etc/pacman.conf; then
    sudo tee -a /etc/pacman.conf >/dev/null <<EOF

[${REPO_NAME}]
SigLevel = Optional TrustAll
Server = file://${REPO_DIR}
EOF
  fi

  echo ">> writing aurutils chroot pacman config: ${AUR_PACMAN_CONF}"
  sudo install -d /etc/aurutils
  # Base the chroot config on devtools' build config, then append the local repo
  # so AUR->AUR dependencies resolve inside the clean chroot.
  if [[ -e /usr/share/devtools/pacman.conf.d/extra.conf ]]; then
    sudo cp /usr/share/devtools/pacman.conf.d/extra.conf "${AUR_PACMAN_CONF}"
  else
    sudo cp /etc/pacman.conf "${AUR_PACMAN_CONF}"
  fi
  if ! grep -q "^\[${REPO_NAME}\]" "${AUR_PACMAN_CONF}"; then
    sudo tee -a "${AUR_PACMAN_CONF}" >/dev/null <<EOF

[${REPO_NAME}]
SigLevel = Optional TrustAll
Server = file://${REPO_DIR}
EOF
  fi

  sudo pacman -Sy
  echo ">> setup complete. Now run: $0 build"
}

do_offline() {
  echo ">> staging ${#OFFLINE_PKGS[@]} official packages (+full deps) into [${REPO_NAME}]"
  local dl tmpdb
  dl="$(mktemp -d)"
  tmpdb="$(mktemp -d)"
  # Empty temp local db => pacman resolves the FULL dependency closure, not merely
  # what's missing on this build host (deps already installed here would otherwise be
  # skipped). Repo definitions still come from /etc/pacman.conf, so multilib must be on.
  # --disable-sandbox: pacman 7's download sandbox drops to an unprivileged user that
  # can't write into the mode-700 mktemp dirs, so let root do the download instead.
  sudo pacman -Syw --noconfirm --disable-sandbox --dbpath "$tmpdb" --cachedir "$dl" "${OFFLINE_PKGS[@]}" "${PACKAGES[@]}"
  cp "$dl"/*.pkg.tar.zst "${REPO_DIR}"/
  # round7: drop superseded versions (version-aware) + orphaned sigs, or the repo
  # accumulates duplicates and downstream db indexing becomes order-dependent
  paccache -rk1 -c "${REPO_DIR}"
  for _s in "${REPO_DIR}"/*.pkg.tar.zst.sig; do [[ -f "${_s%.sig}" ]] || rm -f "$_s"; done
  for _p in "${REPO_DIR}"/*.pkg.tar.zst; do [[ -f "$_p.sig" ]] || gpg --batch --yes --detach-sign --no-armor -u "${GPG_KEY}" "$_p"; done
  repo-add --sign --key "${GPG_KEY}" "${REPO_DIR}/${REPO_NAME}.db.tar.zst" "${REPO_DIR}"/*.pkg.tar.zst
  sudo rm -rf "$dl" "$tmpdb"
  echo ">> offline desktop set staged into ${REPO_DIR}"
}

do_build() {
  echo ">> building ${#PACKAGES[@]} AUR packages into [${REPO_NAME}]"
  aur sync "${sync_flags[@]}" "${PACKAGES[@]}"
  do_offline
  echo ">> done. AUR packages + offline desktop set + db are in ${REPO_DIR}"
}

do_refresh() {
  echo ">> checking upstream AUR for updates to [${REPO_NAME}]"
  aur sync "${sync_flags[@]}" --upgrades
  do_offline # re-pull the official offline set at current versions too
  echo ">> refresh complete. Rebuild the ISO to ship the updated packages."
}

case "${1:-}" in
setup) do_setup ;;
build) do_build ;;
refresh) do_refresh ;;
offline) do_offline ;;
*)
  echo "usage: $0 {setup|build|refresh|offline}" >&2
  exit 1
  ;;
esac
