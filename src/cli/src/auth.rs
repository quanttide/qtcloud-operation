//! 复用 qtcloud-auth 的登录态。
//!
//! `qtcloud-auth login` 把长期令牌按身份云地址存进 `~/.config/quanttide/credentials.json`。
//! CLI 缺省读取它，免得每次手动传 `--token`；显式 `--token` / `QTCLOUD_TOKEN` 仍然优先。

use serde_json::Value;
use std::path::PathBuf;

/// 读取当前网关对应登录态的令牌。显式令牌由调用方先取，这里只做兜底。
pub fn stored_token(api_base_url: &str) -> Option<String> {
    let text = std::fs::read_to_string(credentials_path()?).ok()?;
    token_for_base(&text, api_base_url)
}

fn credentials_path() -> Option<PathBuf> {
    let dir = match std::env::var_os("XDG_CONFIG_HOME") {
        Some(p) if !p.is_empty() => PathBuf::from(p),
        _ => PathBuf::from(std::env::var_os("HOME")?).join(".config"),
    };
    Some(dir.join("quanttide").join("credentials.json"))
}

/// 在凭据 JSON 里挑与当前网关同主机的登录态；只有一条时直接用。
pub fn token_for_base(json: &str, api_base_url: &str) -> Option<String> {
    let v: Value = serde_json::from_str(json).ok()?;
    let obj = v.as_object()?;
    if let Some(host) = url_host(api_base_url) {
        for (base, entry) in obj {
            if url_host(base).as_deref() == Some(host.as_str()) {
                if let Some(t) = entry.get("token").and_then(Value::as_str) {
                    return Some(t.to_string());
                }
            }
        }
    }
    if obj.len() == 1 {
        return obj
            .values()
            .next()?
            .get("token")
            .and_then(Value::as_str)
            .map(str::to_string);
    }
    None
}

fn url_host(url: &str) -> Option<String> {
    let rest = url.split_once("://")?.1;
    let host = rest.split('/').next()?;
    (!host.is_empty()).then(|| host.to_string())
}

#[cfg(test)]
mod tests {
    use super::{token_for_base, url_host};

    #[test]
    fn picks_entry_by_host() {
        let json = r#"{
          "https://api.quanttide.com/qtcloud-auth": {"token":"t-prod","name":"a","created_at":"x"},
          "https://staging.example.com/qtcloud-auth": {"token":"t-stage","name":"b","created_at":"y"}
        }"#;
        assert_eq!(
            token_for_base(json, "https://api.quanttide.com/qtcloud-operation"),
            Some("t-prod".to_string())
        );
        assert_eq!(
            token_for_base(json, "https://staging.example.com/qtcloud-operation"),
            Some("t-stage".to_string())
        );
    }

    #[test]
    fn falls_back_to_only_entry() {
        let json = r#"{"https://api.quanttide.com/qtcloud-auth":{"token":"t","name":"a","created_at":"x"}}"#;
        assert_eq!(
            token_for_base(json, "http://127.0.0.1:8080"),
            Some("t".to_string())
        );
    }

    #[test]
    fn missing_when_ambiguous_and_no_host_match() {
        let json = r#"{
          "https://a.com/qtcloud-auth": {"token":"t1"},
          "https://b.com/qtcloud-auth": {"token":"t2"}
        }"#;
        assert_eq!(
            token_for_base(json, "https://c.com/qtcloud-operation"),
            None
        );
    }

    #[test]
    fn host_parsing() {
        assert_eq!(
            url_host("https://api.quanttide.com/qtcloud-operation"),
            Some("api.quanttide.com".to_string())
        );
        assert_eq!(url_host("not a url"), None);
    }
}
