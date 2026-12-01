#!/bin/sh
# SPDX-FileCopyrightText: 2026 Nikolay Govorov <me@govorov.online>
# SPDX-License-Identifier: BSD-3-Clause

set -e

PROGRAM=pkg-earth
PKG_EARTH_USER=${PKG_EARTH_USER:-pkg-earth}
PKG_EARTH_GROUP=${PKG_EARTH_GROUP:-${PKG_EARTH_USER}}

if ! getent group $PKG_EARTH_GROUP >/dev/null; then
  groupadd --system $PKG_EARTH_GROUP
fi

if ! getent passwd $PKG_EARTH_USER >/dev/null; then
  useradd --system --gid $PKG_EARTH_GROUP --no-create-home --shell /usr/sbin/nologin $PKG_EARTH_USER
fi
