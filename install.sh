#!/bin/sh
# Installs Vertex (the `vertex` and `vsc` commands and the standard library)
# on Linux and macOS:
#
#     curl -fsSL https://vertex-language.github.io/install.sh | sh
#
# Settings, all optional:
#     VERTEX_VERSION=v0.1.0        a release tag (default: the latest release)
#     VERTEX_HOME=DIR              where to install (default: ~/.vertex)
#     VERTEX_NO_MODIFY_PATH=1      don't add VERTEX_HOME/bin to your shell profile
#
# The archive is checked against the release's SHA256SUMS.txt before anything
# is installed. Source: https://github.com/vertex-language/vertex-language.github.io

set -eu

REPO="vertex-language/vertex"

say() { printf 'vertex-install: %s\n' "$*"; }
err() { printf 'vertex-install: error: %s\n' "$*" >&2; exit 1; }
has() { command -v "$1" > /dev/null 2>&1; }

download() { # URL FILE
    if has curl; then
        curl --proto '=https' --tlsv1.2 -fsSL --retry 3 -o "$2" "$1"
    elif has wget; then
        wget --https-only -q -O "$2" "$1"
    else
        err "needs curl or wget to download Vertex"
    fi
}

sha256() { # FILE
    if has sha256sum; then
        sha256sum "$1" | cut -d ' ' -f 1
    elif has shasum; then
        shasum -a 256 "$1" | cut -d ' ' -f 1
    elif has openssl; then
        openssl dgst -sha256 "$1" | sed 's/.*= *//'
    else
        err "needs sha256sum, shasum or openssl to check the download"
    fi
}

detect_platform() {
    case "$(uname -s)" in
        Linux) os=linux ;;
        Darwin) os=darwin ;;
        MINGW* | MSYS* | CYGWIN*) err "on Windows, run in PowerShell: irm https://vertex-language.github.io/install.ps1 | iex" ;;
        *) err "no Vertex release for $(uname -s) yet" ;;
    esac
    case "$(uname -m)" in
        x86_64 | amd64) arch=x86_64 ;;
        aarch64 | arm64) arch=aarch64 ;;
        *) err "no Vertex release for $(uname -m) yet" ;;
    esac
    # The Linux builds link against glibc: they can't run on musl systems such as Alpine.
    if [ "$os" = linux ] && { ls /lib/ld-musl-* > /dev/null 2>&1 || ldd --version 2>&1 | grep -qi musl; }; then
        err "the Linux builds need glibc, and this system uses musl (Alpine?): build from source instead, see https://github.com/vertex-language/vertex#build-from-source"
    fi
    # A shell under Rosetta reports x86_64 on Apple silicon: use the native build.
    if [ "$os" = darwin ] && [ "$arch" = x86_64 ] && [ "$(sysctl -n hw.optional.arm64 2> /dev/null || echo 0)" = 1 ]; then
        arch=aarch64
    fi
}

add_to_path() { # BIN
    bin="$1"
    case ":${PATH:-}:" in *":$bin:"*) return 0 ;; esac
    line="export PATH=\"$bin:\$PATH\""
    if [ "${VERTEX_NO_MODIFY_PATH:-0}" = 1 ]; then
        say "add $bin to your PATH:  $line"
        return 0
    fi
    case "$(basename "${SHELL:-sh}")" in
        fish)
            conf="${XDG_CONFIG_HOME:-$HOME/.config}/fish/conf.d/vertex.fish"
            mkdir -p "$(dirname "$conf")"
            printf 'fish_add_path -g "%s"\n' "$bin" > "$conf"
            say "added $bin to PATH in $conf"
            say "open a new terminal, or run:  fish_add_path \"$bin\""
            return 0
            ;;
        zsh) profile="${ZDOTDIR:-$HOME}/.zshrc" ;;
        bash) if [ "$os" = darwin ]; then profile="$HOME/.bash_profile"; else profile="$HOME/.bashrc"; fi ;;
        *) profile="$HOME/.profile" ;;
    esac
    if ! grep -qs "# added by the Vertex installer" "$profile"; then
        printf '\n%s  # added by the Vertex installer\n' "$line" >> "$profile"
    fi
    say "added $bin to PATH in $profile"
    say "open a new terminal, or run:  $line"
}

check_linker() {
    [ "$os" = linux ] || return 0
    has cc && return 0
    say "warning: vertex links programs with the system C compiler, and \`cc\` isn't installed. Install it with:"
    if has apt-get; then say "    sudo apt-get install build-essential"
    elif has dnf; then say "    sudo dnf install gcc"
    elif has yum; then say "    sudo yum install gcc"
    elif has pacman; then say "    sudo pacman -S gcc"
    elif has zypper; then say "    sudo zypper install gcc"
    elif has apk; then say "    sudo apk add build-base"
    else say "    your distribution's gcc or clang package"
    fi
}

main() {
    detect_platform
    version="${VERTEX_VERSION:-latest}"
    home="${VERTEX_HOME:-$HOME/.vertex}"
    name="vertex-$os-$arch"
    archive="$name.tar.gz"
    if [ "$version" = latest ]; then
        base="https://github.com/$REPO/releases/latest/download"
    else
        base="https://github.com/$REPO/releases/download/$version"
    fi

    tmp="$(mktemp -d 2> /dev/null || mktemp -d -t vertex-install)"
    trap 'rm -rf "$tmp"' EXIT
    trap 'exit 130' INT TERM

    say "downloading $archive ($version)"
    download "$base/$archive" "$tmp/$archive" || err "couldn't download $base/$archive"
    download "$base/SHA256SUMS.txt" "$tmp/SHA256SUMS.txt" || err "couldn't download $base/SHA256SUMS.txt"

    want="$(awk -v f="$archive" '$2 == f || $2 == "*" f { print $1 }' "$tmp/SHA256SUMS.txt")"
    [ -n "$want" ] || err "SHA256SUMS.txt has no entry for $archive"
    got="$(sha256 "$tmp/$archive")"
    [ "$want" = "$got" ] || err "checksum mismatch for $archive (expected $want, got $got): not installing"
    say "checksum ok"

    tar -xzf "$tmp/$archive" -C "$tmp"
    [ -x "$tmp/$name/bin/vsc" ] && [ -x "$tmp/$name/bin/vertex" ] || err "$archive doesn't hold bin/vsc and bin/vertex"

    # Replace the binaries and the library; keep VERTEX_HOME/git (fetched modules).
    mkdir -p "$home/bin" "$home/lib/vsc"
    rm -rf "$home/lib/vsc/library" "$home/lib/vsc/cache"
    for exe in vsc vertex; do
        cp "$tmp/$name/bin/$exe" "$home/bin/$exe.new"
        chmod 755 "$home/bin/$exe.new"
        mv -f "$home/bin/$exe.new" "$home/bin/$exe"
    done
    cp -R "$tmp/$name/lib/vsc/library" "$home/lib/vsc/library"
    if [ "$os" = darwin ] && has codesign; then
        codesign --force --sign - "$home/bin/vsc" "$home/bin/vertex" 2> /dev/null || true
    fi

    # Build the standard library's metadata now, as `./x install` does.
    say "building the standard library's metadata"
    mkdir -p "$tmp/probe"
    printf 'package main\n\nfunc main() {}\n' > "$tmp/probe/main.vs"
    if ! "$home/bin/vsc" --emit=metadata --module-type bin -o "$tmp/probe/main.vmeta" "$tmp/probe/main.vs"; then
        say "warning: vsc couldn't build the standard library's metadata; it will try again on first use"
    fi

    say "installed $("$home/bin/vertex" --version 2> /dev/null || echo vertex) in $home"
    check_linker
    add_to_path "$home/bin"
}

main "$@"
