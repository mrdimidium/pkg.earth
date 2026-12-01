# SPDX-FileCopyrightText: 2026 Nikolay Govorov <me@govorov.online>
# SPDX-License-Identifier: BSD-3-Clause

FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0

RUN apt-get update \
    && apt-get install --yes --no-install-recommends ca-certificates libssl3t64 \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --gid 10000 pkg-earth \
    && useradd --uid 10000 --gid 10000 --no-create-home --shell /usr/sbin/nologin pkg-earth \
    && install -d -m 0750 -o 10000 -g 10000 /var/lib/pkg-earth

LABEL org.opencontainers.image.source="https://github.com/mrdimidium/pkg.earth" \
      org.opencontainers.image.licenses="BSD-3-Clause"

COPY --chmod=0755 .container/pkg-earth /usr/local/bin/pkg-earth
COPY pkg/pkg-earth.toml /etc/pkg-earth.toml
COPY LICENSE README.md /usr/share/doc/pkg-earth/
COPY LICENSES/ /usr/share/doc/pkg-earth/LICENSES/

USER 10000:10000
EXPOSE 2025
VOLUME ["/var/lib/pkg-earth"]
ENTRYPOINT ["/usr/local/bin/pkg-earth"]
CMD ["--config=/etc/pkg-earth.toml"]
