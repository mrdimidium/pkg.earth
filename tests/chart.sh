#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Nikolay Govorov <me@govorov.online>
# SPDX-License-Identifier: BSD-3-Clause

set -euo pipefail
cd "$(dirname "$0")/.."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

helm lint --strict pkg/chart
helm template test pkg/chart > "$tmp/default.yaml"
helm template test pkg/chart --set persistence.enabled=false > "$tmp/ephemeral.yaml"
helm template test pkg/chart --set persistence.existingClaim=existing-state > "$tmp/existing-pvc.yaml"
helm template test pkg/chart --set config.existingConfigMap=external-config > "$tmp/external-config.yaml"
helm template test pkg/chart --set route.enabled=true \
  --set 'route.hostnames[0]=packages.example.com' > "$tmp/route.yaml"
helm template test pkg/chart --set image.digest=sha256:testdigest \
  --set serviceAccountName=custom-account \
  --set 'config.server.trustedProxies[0]=10.0.0.0/8' \
  --set 'config.server.trustedProxies[1]=fd00::/8' \
  --set config.log.level=debug --set config.log.format=pretty > "$tmp/overrides.yaml"

python3 - "$tmp" <<'PY'
import pathlib
import re
import sys
import textwrap
import tomllib

root = pathlib.Path(sys.argv[1])
def read(name):
    return (root / name).read_text()

default = read("default.yaml")
assert "ghcr.io/mrdimidium/pkg.earth:dev" in default
assert "containerPort: 2025" in default
assert "mountPath: /var/lib/pkg-earth" in default
assert "kind: PersistentVolumeClaim" in default
assert "kubernetes.io/arch: amd64" in default
match = re.search(r"(?m)^  pkg-earth\.toml: \|\n((?:    .*\n|\n)+)", default)
assert match, "ConfigMap must contain pkg-earth.toml"
config = tomllib.loads(textwrap.dedent(match.group(1)))
assert config["dirname"] == "/var/lib/pkg-earth"
assert config["listen"][0]["addr"] == "0.0.0.0:2025"
assert config["log"]["format"] == "json"
assert config["log"]["level"] == "info"
assert "logging" not in config
assert config["server"]["trusted_proxies"] == []
assert config["server"]["shutdown_timeout"] == 60
assert config["backends"]["go"]["refresh_interval"] == 3600
assert "telemetry" not in config
assert "emptyDir: {}" in read("ephemeral.yaml")
assert "kind: PersistentVolumeClaim" not in read("ephemeral.yaml")
assert "claimName: existing-state" in read("existing-pvc.yaml")
assert "kind: PersistentVolumeClaim" not in read("existing-pvc.yaml")
assert "kind: ConfigMap" not in read("external-config.yaml")
assert "name: external-config" in read("external-config.yaml")
assert "kind: HTTPRoute" in read("route.yaml")
assert "packages.example.com" in read("route.yaml")
assert "ghcr.io/mrdimidium/pkg.earth@sha256:testdigest" in read("overrides.yaml")
assert 'serviceAccountName: "custom-account"' in read("overrides.yaml")
match = re.search(r"(?m)^  pkg-earth\.toml: \|\n((?:    .*\n|\n)+)", read("overrides.yaml"))
assert match
custom = tomllib.loads(textwrap.dedent(match.group(1)))
assert custom["server"]["trusted_proxies"] == ["10.0.0.0/8", "fd00::/8"]
assert custom["log"]["level"] == "debug"
assert custom["log"]["format"] == "pretty"
print("Helm chart rendering and configuration checks passed")
PY
