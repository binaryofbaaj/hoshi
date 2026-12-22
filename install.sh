#!/bin/sh
# hoshi installer. Usage:
#   curl -fsSL https://raw.githubusercontent.com/binaryofbaaj/hoshi/main/install.sh | sh
# Options (environment): PREFIX=~/.local (install location), HOSHI_FROM_SOURCE=1 (build instead of download).
set -eu

REPO="${HOSHI_REPO:-binaryofbaaj/hoshi}"
PREFIX="${PREFIX:-$HOME/.local}"

say() { printf '\033[38;5;153mhoshi\033[0m %s\n' "$1"; }
fail() { printf '\033[1;31mhoshi\033[0m %s\n' "$1" >&2; exit 1; }

[ "$(uname -s)" = "Darwin" ] || fail "This installer is for macOS. On Windows, see install.ps1 in the README."
major=$(sw_vers -productVersion | cut -d. -f1)
[ "$major" -ge 13 ] || fail "hoshi needs macOS 13 Ventura or later (this Mac runs $(sw_vers -productVersion))."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

if [ "${HOSHI_FROM_SOURCE:-0}" != "1" ] &&
   curl -fsSL "https://github.com/$REPO/releases/latest/download/hoshi-macos.tar.gz" -o "$tmp/hoshi.tar.gz" 2>/dev/null; then
    tar -xzf "$tmp/hoshi.tar.gz" -C "$tmp"
    say "Downloaded the latest release."
else
    if ! xcrun --find swiftc >/dev/null 2>&1; then
        xcode-select --install 2>/dev/null || true
        fail "Building needs Apple's Command Line Tools. Finish their install, then run this again."
    fi
    say "Building from source..."
    curl -fsSL "https://github.com/$REPO/archive/refs/heads/main.tar.gz" | tar -xz -C "$tmp"
    src=$(find "$tmp" -maxdepth 1 -type d -name 'hoshi*' | head -n 1)
    (cd "$src" && make -s .build/hoshi) || fail "Build failed."
    mkdir -p "$tmp/hoshi/bin" && cp "$src/.build/hoshi" "$tmp/hoshi/bin/"
fi

[ -x "$tmp/hoshi/bin/hoshi" ] || fail "The download didn't contain hoshi."
mkdir -p "$PREFIX/bin"
cp "$tmp/hoshi/bin/hoshi" "$PREFIX/bin/hoshi"
xattr -d com.apple.quarantine "$PREFIX/bin/hoshi" 2>/dev/null || true
"$PREFIX/bin/hoshi" --help >/dev/null || fail "Installed, but hoshi didn't start. Try HOSHI_FROM_SOURCE=1."

case ":$PATH:" in
    *":$PREFIX/bin:"*) ;;
    *)
        rc="$HOME/.zshrc"
        [ "${SHELL##*/}" = "bash" ] && rc="$HOME/.bash_profile"
        line="export PATH=\"$PREFIX/bin:\$PATH\""
        if ! grep -qsF "$line" "$rc"; then
            printf '\n# Added by the hoshi installer\n%s\n' "$line" >> "$rc"
            say "Added $PREFIX/bin to your PATH in $rc. Open a new terminal tab to use it."
        fi
        ;;
esac

say "Installed. Run:  hoshi"
say "Set your city once:  hoshi --city YOUR_CITY"
say "Uninstall:  rm \"$PREFIX/bin/hoshi\" && rm -rf ~/.config/hoshi"
