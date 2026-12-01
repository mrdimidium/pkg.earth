#!/bin/sh
# SPDX-FileCopyrightText: 2026 Nikolay Govorov <me@govorov.online>
# SPDX-License-Identifier: BSD-3-Clause

set -e

if [ -x "/bin/systemctl" ] && [ -d /run/systemd/system ] && [ -f /usr/lib/systemd/system/pkg-earth.service ]; then
  /bin/systemctl daemon-reload
  /bin/systemctl enable pkg-earth
fi
