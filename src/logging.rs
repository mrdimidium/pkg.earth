// SPDX-FileCopyrightText: 2026 Nikolay Govorov <me@govorov.online>
// SPDX-License-Identifier: BSD-3-Clause

use tracing_subscriber::EnvFilter;

use crate::config::{LogConfig, LogLevel, StdoutFormat};

pub fn init(config: &LogConfig) {
    let filter = if config.enabled {
        let default = match config.log_level {
            LogLevel::Trace => "trace",
            LogLevel::Debug => "debug",
            LogLevel::Info => "info",
            LogLevel::Warning => "warn",
            LogLevel::Error => "error",
        };
        match std::env::var_os("PKG_EARTH_LOG") {
            Some(value) => {
                EnvFilter::try_new(value.to_string_lossy()).expect("invalid PKG_EARTH_LOG filter")
            }
            None => EnvFilter::new(default),
        }
    } else {
        EnvFilter::new("off")
    };

    let subscriber = tracing_subscriber::fmt()
        .with_writer(std::io::stdout)
        .with_env_filter(filter);
    match config.log_format {
        StdoutFormat::Pretty => subscriber.pretty().init(),
        StdoutFormat::Json => subscriber.json().init(),
    }
}
