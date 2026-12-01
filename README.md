# pkg.earth — tiny packages caching proxy

Soon humanity will go to Mars and in order for the colonists to be able
to program, we will need a local mirror of packages.

## Installation

Please note that the project is in its infancy and
is **not** intended for production use.

### Container (Linux AMD64)

```bash
docker run -d --name pkg-earth \
  -p 2025:2025 \
  -v pkg-earth-state:/var/lib/pkg-earth \
  ghcr.io/mrdimidium/pkg.earth:dev
```

Open http://localhost:2025/. The container runs as UID/GID 10000 and stores its
cache in `/var/lib/pkg-earth`. When using a bind mount instead of a named volume,
make the directory writable by UID/GID 10000.

To customize the configuration, mount your TOML file at `/etc/pkg-earth.toml`.
The default container configuration is in [pkg/pkg-earth.toml](pkg/pkg-earth.toml).

### Kubernetes (Helm)

Charts are published to `oci://ghcr.io/mrdimidium/charts/pkg-earth`.
Use the chart version shown in the
[dev release](https://github.com/mrdimidium/pkg.earth/releases/tag/dev):

```bash
helm upgrade --install pkg-earth oci://ghcr.io/mrdimidium/charts/pkg-earth \
  --version <chart-version>
```

The chart enables persistent storage by default and schedules pods on AMD64
nodes. See [pkg/chart/values.yaml](pkg/chart/values.yaml) for
configuration, storage, image, and Gateway API HTTPRoute options.

### Releases

Pushes to `main` update the prerelease named **dev**, the container tag `:dev`,
and a versioned Helm chart (`0.1.0-dev.<timestamp>.<run>.<attempt>`).
Tags `v<version>` matching `Cargo.toml` publish a versioned release and the
container tag `:latest`. Immutable container versions and `sha-<commit>` tags
are also published. PRs build and test artifacts without publishing them.

GitHub releases include the Linux AMD64 binary archive, Helm chart archive,
and `SHA256SUMS`. DEB/RPM packages are no longer built or published.

## Build from source

1. Install build dependencies:
    - Fedora/RedHat: `sudo dnf install gcc openssl-devel pkg-config`
    - Debian/Ubuntu: `sudo apt install build-essential libssl-dev pkg-config`
1. Clone repo: `git clone https://github.com/mrdimidium/pkg.earth.git && cd pkg.earth`
1. Install [mise](https://mise.jdx.dev/) and provision the pinned toolchain: `mise install`
1. Build from source: `mise exec -- cargo build --release --locked`
1. Install manually

    ```bash
    sudo groupadd --system pkg-earth
    sudo useradd --system --gid pkg-earth --no-create-home --shell /usr/sbin/nologin pkg-earth
    sudo install -m 700 -o pkg-earth ./pkg/pkg-earth.toml     /etc/
    sudo install -m 755 -o root   ./pkg/pkg-earth.service  /usr/lib/systemd/system
    sudo install -m 755 -o root   target/release/pkg-earth /usr/local/bin/
    ```

1. start systemd service: `sudo systemctl enable --now pkg-earth`

## License

Copyright (c) 2026 Nikolay Govorov.

Source code is licensed under the [BSD 3-Clause License](LICENSE)
(SPDX: `BSD-3-Clause`).

The bundled JetBrains Mono font files are licensed under OFL-1.1.
