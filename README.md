# pkg.earth — tiny packages caching proxy

Soon humanity will go to Mars and in order for the colonists to be able
to program, we will need a local mirror of packages.

## Installation

Please note that the project is in its infancy and
is **not** intended for production use.

**Debian/Ubuntu:**

```bash
sudo apt install curl gnupg

curl -fsSL https://github.com/mrdimidium/pkg.earth/releases/download/dev/public.gpg | sudo gpg --dearmor -o /usr/share/keyrings/pkg-earth.gpg
echo "deb [signed-by=/usr/share/keyrings/pkg-earth.gpg] https://zorian.hel1.your-objectstorage.com/apt/ dev main" | sudo tee /etc/apt/sources.list.d/pkg-earth.list
sudo apt update && sudo apt install pkg-earth

sudo systemctl enable --now pkg-earth
```

**Fedora/RedHat:**

```bash
sudo rpm --import https://github.com/mrdimidium/pkg.earth/releases/download/dev/public.gpg
sudo dnf config-manager --add-repo https://zorian.hel1.your-objectstorage.com/rpm/
sudo dnf install pkg-earth

sudo systemctl enable --now pkg-earth
```

## Build from source

1. Install build dependencies:
    - Fedora/RedHat: `sudo dnf install gcc openssl-devel pkg-config`
    - Debian/Ubuntu: `sudo apt install build-essential libssl-dev pkg-config`
1. Clone repo: `git clone https://github.com/mrdimidium/pkg.earth.git && cd pkg.earth`
1. Build from source: `cargo build --release`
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
