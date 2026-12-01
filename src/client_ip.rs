// SPDX-FileCopyrightText: 2026 Nikolay Govorov <me@govorov.online>
// SPDX-License-Identifier: BSD-3-Clause

use std::net::{IpAddr, SocketAddr};
use std::sync::Arc;

use axum::extract::ConnectInfo;
use axum::http::Request;
use ipnet::IpNet;

/// Resolve the client through a chain of explicitly trusted reverse proxies.
#[derive(Clone)]
pub struct ClientIpKeyExtractor {
    trusted_proxies: Arc<[IpNet]>,
}

impl ClientIpKeyExtractor {
    pub fn new(trusted_proxies: Vec<IpNet>) -> Self {
        Self {
            trusted_proxies: trusted_proxies.into(),
        }
    }

    fn is_trusted(&self, ip: IpAddr) -> bool {
        self.trusted_proxies
            .iter()
            .any(|network| network.contains(&ip) || network.contains(&ip.to_canonical()))
    }

    pub fn client_ip<T>(&self, req: &Request<T>) -> Option<IpAddr> {
        let peer = req.extensions().get::<ConnectInfo<SocketAddr>>()?.0.ip();
        if !self.is_trusted(peer) {
            return Some(peer.to_canonical());
        }

        // Reject the entire header on malformed input rather than skipping an
        // untrusted hop. Include repeated headers, preserving their order.
        let mut chain = Vec::new();
        for header in req.headers().get_all("x-forwarded-for") {
            let Ok(value) = header.to_str() else {
                return Some(peer.to_canonical());
            };
            for hop in value.split(',') {
                let Ok(ip) = hop.trim().parse::<IpAddr>() else {
                    return Some(peer.to_canonical());
                };
                chain.push(ip);
            }
        }

        let mut client = peer;
        for hop in chain.into_iter().rev() {
            if !self.is_trusted(client) {
                break;
            }
            client = hop;
        }
        Some(client.to_canonical())
    }
}

impl tower_governor::key_extractor::KeyExtractor for ClientIpKeyExtractor {
    type Key = IpAddr;

    fn name(&self) -> &'static str {
        "ClientIpKeyExtractor"
    }

    fn extract<T>(&self, req: &Request<T>) -> Result<Self::Key, tower_governor::GovernorError> {
        self.client_ip(req)
            .ok_or(tower_governor::GovernorError::UnableToExtractKey)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use tower_governor::key_extractor::KeyExtractor;

    fn extractor() -> ClientIpKeyExtractor {
        ClientIpKeyExtractor::new(vec![
            "10.0.0.0/8".parse().unwrap(),
            "fd00::/8".parse().unwrap(),
        ])
    }

    fn request(peer: &str, headers: &[&str]) -> Request<()> {
        let mut req = Request::new(());
        req.extensions_mut()
            .insert(ConnectInfo(peer.parse::<SocketAddr>().unwrap()));
        for header in headers {
            req.headers_mut()
                .append("x-forwarded-for", header.parse().unwrap());
        }
        req
    }

    #[test]
    fn trusted_proxy_chains() {
        for (peer, headers, expected) in [
            ("10.0.0.1:80", vec![], "10.0.0.1"),
            ("10.0.0.1:80", vec!["198.51.100.1"], "198.51.100.1"),
            (
                "10.0.0.1:80",
                vec!["198.51.100.1, 10.1.0.1"],
                "198.51.100.1",
            ),
            (
                "10.0.0.1:80",
                vec!["198.51.100.1", "10.1.0.1"],
                "198.51.100.1",
            ),
            (
                "10.0.0.1:80",
                vec!["198.51.100.99, 203.0.113.1"],
                "203.0.113.1",
            ),
            ("10.0.0.1:80", vec!["10.2.0.1, 10.1.0.1"], "10.2.0.1"),
            ("[fd00::1]:80", vec!["2001:db8::1, fd00::2"], "2001:db8::1"),
            (
                "[::ffff:10.0.0.1]:80",
                vec!["::ffff:198.51.100.1"],
                "198.51.100.1",
            ),
        ] {
            assert_eq!(
                extractor().extract(&request(peer, &headers)).unwrap(),
                expected.parse::<IpAddr>().unwrap(),
                "peer={peer}, headers={headers:?}"
            );
        }
    }

    #[test]
    fn untrusted_peers_cannot_spoof_client_ip() {
        let req = request("203.0.113.1:80", &["198.51.100.1, 10.0.0.1"]);
        assert_eq!(
            extractor().extract(&req).unwrap().to_string(),
            "203.0.113.1"
        );
        let req = request("10.0.0.1:80", &["198.51.100.1"]);
        assert_eq!(
            ClientIpKeyExtractor::new(vec![])
                .extract(&req)
                .unwrap()
                .to_string(),
            "10.0.0.1"
        );
    }

    #[test]
    fn malformed_chains_fall_back_to_peer() {
        for value in [
            "",
            "unknown",
            "198.51.100.1, invalid, 10.1.0.1",
            "198.51.100.1,",
            "198.51.100.1:1234",
            "[2001:db8::1]",
        ] {
            assert_eq!(
                extractor()
                    .extract(&request("10.0.0.1:80", &[value]))
                    .unwrap()
                    .to_string(),
                "10.0.0.1"
            );
        }
    }

    #[test]
    fn non_text_header_falls_back_to_peer() {
        let mut req = request("10.0.0.1:80", &[]);
        req.headers_mut().insert(
            "x-forwarded-for",
            axum::http::HeaderValue::from_bytes(b"\xff").unwrap(),
        );
        assert_eq!(extractor().extract(&req).unwrap().to_string(), "10.0.0.1");
    }

    #[test]
    fn headers_without_socket_peer_are_not_trusted() {
        let req = Request::builder()
            .header("x-forwarded-for", "198.51.100.1")
            .body(())
            .unwrap();
        assert!(extractor().extract(&req).is_err());
    }
}
