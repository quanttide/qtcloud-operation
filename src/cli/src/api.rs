//! Provider API 客户端。

use serde_json::Value;

/// 指向 `qtcloud-operation/provider` 的 HTTP 客户端。
pub struct ApiClient {
    base_url: String,
    token: Option<String>,
}

impl ApiClient {
    pub fn new(base_url: &str, token: Option<String>) -> Self {
        ApiClient {
            base_url: base_url.trim_end_matches('/').to_string(),
            token,
        }
    }

    pub fn get(&self, resource: &str) -> Result<Value, String> {
        self.request("GET", resource, None)
    }

    pub fn post(&self, resource: &str, body: &Value) -> Result<Value, String> {
        self.request("POST", resource, Some(body))
    }

    pub fn put(&self, resource: &str, body: &Value) -> Result<Value, String> {
        self.request("PUT", resource, Some(body))
    }

    pub fn delete(&self, resource: &str) -> Result<Value, String> {
        self.request("DELETE", resource, None)
    }

    fn request(&self, method: &str, resource: &str, body: Option<&Value>) -> Result<Value, String> {
        let url = format!("{}/{}", self.base_url, resource);
        let req = match method {
            "GET" => ureq::get(&url),
            "POST" => ureq::post(&url),
            "PUT" => ureq::put(&url),
            "DELETE" => ureq::delete(&url),
            _ => return Err(format!("不支持的请求方法: {method}")),
        };
        let req = match &self.token {
            Some(token) => req.set("Authorization", &format!("Bearer {token}")),
            None => req,
        };

        let resp = match body {
            Some(body) => req.send_json(body),
            None => req.call(),
        };
        // ureq 把非 2xx 当错误返回，这里把响应体带出来，别丢成裸状态码。
        let resp = match resp {
            Ok(resp) => resp,
            Err(ureq::Error::Status(code, resp)) => {
                let text = resp.into_string().unwrap_or_default();
                return Err(format!("HTTP {code}: {}", text.trim()));
            }
            Err(e) => return Err(format!("请求失败: {e}")),
        };

        let status = resp.status();
        let text = resp
            .into_string()
            .map_err(|e| format!("读取响应失败: {e}"))?;

        if !(200..300).contains(&status) {
            return Err(format!("HTTP {status}: {text}"));
        }
        if text.trim().is_empty() {
            return Ok(Value::Null);
        }
        serde_json::from_str(&text).map_err(|e| format!("无效 JSON: {e}"))
    }
}
