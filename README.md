# vertex-language.github.io

The installers for [Vertex](https://github.com/vertex-language/vertex), served by GitHub Pages.

```bash
# macOS and Linux
curl -fsSL https://vertex-language.github.io/install.sh | sh
```

On Windows, use [WSL](https://learn.microsoft.com/windows/wsl/install) and the
command above for now: vsc can't link programs on Windows yet. `install.ps1` is
ready for when it can (`irm https://vertex-language.github.io/install.ps1 | iex`);
until a release has Windows builds, it stops and points at WSL.

`install.sh` downloads the release archive for your platform from
[vertex-language/vertex releases](https://github.com/vertex-language/vertex/releases),
check it against the release's `SHA256SUMS.txt`, install `vertex`, `vsc` and the
standard library into `~/.vertex`, build the
standard library's metadata, and add `~/.vertex/bin` to your `PATH`.

| Setting | Default | |
| :--- | :--- | :--- |
| `VERTEX_VERSION` | `latest` | A release tag to install, such as `v0.1.0` |
| `VERTEX_HOME` | `~/.vertex` | Where to install |
| `VERTEX_NO_MODIFY_PATH` | unset | Set to `1` to leave your shell profile (or user `PATH`) alone |

```bash
curl -fsSL https://vertex-language.github.io/install.sh | VERTEX_VERSION=v0.1.0 sh
```

To uninstall, delete `~/.vertex` (and the line the installer added to your shell profile).

Releases are built and published by
[`release.yml`](https://github.com/vertex-language/vertex/blob/main/.github/workflows/release.yml)
in the vertex repository when a version tag is pushed.

`.github/workflows/test.yml` runs both installers on every supported platform
on each push and weekly, including a tampered-checksum check and Alpine (musl,
which the glibc builds don't support: the installer says so and stops).
