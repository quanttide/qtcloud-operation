use clap::Subcommand;
use serde_json::{json, Value};

use crate::api::ApiClient;

/// 用户故事子命令：对齐标准库 `quanttide_operation::Story`，输入直接吃 JSON。
#[derive(Subcommand)]
pub enum StoryCmd {
    /// 列出用户故事
    List,
    /// 查看用户故事详情
    Get {
        /// 故事 ID
        id: String,
    },
    /// 新建用户故事（请求体为 JSON）
    Create {
        /// 用户故事 JSON（name / label / story / criteria）
        #[arg(long)]
        json: String,
        /// 业务标记（平台层元数据，可选）
        #[arg(long)]
        business: Option<String>,
        /// 产品标记（平台层元数据，可选）
        #[arg(long)]
        product: Option<String>,
    },
    /// 更新用户故事（请求体为 JSON）
    Update {
        /// 故事 ID
        id: String,
        /// 用户故事 JSON
        #[arg(long)]
        json: String,
        /// 业务标记
        #[arg(long)]
        business: Option<String>,
        /// 产品标记
        #[arg(long)]
        product: Option<String>,
    },
    /// 删除用户故事
    Delete {
        /// 故事 ID
        id: String,
    },
}

fn parse_json(raw: &str) -> Result<Value, String> {
    serde_json::from_str(raw).map_err(|e| format!("JSON 解析失败: {e}"))
}

/// 把平台层的业务/产品标记并进故事 JSON 的顶层（划分范围未定，仅自由字符串）。
fn merge_scope(
    body: &mut Value,
    business: Option<String>,
    product: Option<String>,
) -> Result<(), String> {
    let obj = body.as_object_mut().ok_or("故事 JSON 必须是对象")?;
    if let Some(b) = business {
        obj.insert("business".into(), json!(b));
    }
    if let Some(p) = product {
        obj.insert("product".into(), json!(p));
    }
    Ok(())
}

pub fn run(api: &ApiClient, cmd: StoryCmd) -> Result<String, String> {
    match cmd {
        StoryCmd::List => {
            let list = api.get("stories")?;
            let arr = list.as_array().ok_or("响应不是数组")?;
            if arr.is_empty() {
                return Ok("暂无用户故事".to_string());
            }
            let mut out = String::from("ID\tbusiness\tproduct\tname\tlabel\n");
            for v in arr {
                let id = v.get("id").and_then(Value::as_str).unwrap_or("");
                let business = v.get("business").and_then(Value::as_str).unwrap_or("");
                let product = v.get("product").and_then(Value::as_str).unwrap_or("");
                let name = v.get("name").and_then(Value::as_str).unwrap_or("");
                let label = v.get("label").and_then(Value::as_str).unwrap_or("");
                out.push_str(&format!("{id}\t{business}\t{product}\t{name}\t{label}\n"));
            }
            Ok(out.trim_end().to_string())
        }
        StoryCmd::Get { id } => {
            let v = api.get(&format!("stories/{id}"))?;
            serde_json::to_string_pretty(&v).map_err(|e| format!("响应不是合法 JSON: {e}"))
        }
        StoryCmd::Create {
            json,
            business,
            product,
        } => {
            let mut body = parse_json(&json)?;
            merge_scope(&mut body, business, product)?;
            let v = api.post("stories", &body)?;
            let id = v.get("id").and_then(Value::as_str).unwrap_or("");
            Ok(format!("已创建用户故事 {id}"))
        }
        StoryCmd::Update {
            id,
            json,
            business,
            product,
        } => {
            let mut body = parse_json(&json)?;
            merge_scope(&mut body, business, product)?;
            let v = api.put(&format!("stories/{id}"), &body)?;
            let rid = v.get("id").and_then(Value::as_str).unwrap_or(id.as_str());
            Ok(format!("已更新用户故事 {rid}"))
        }
        StoryCmd::Delete { id } => {
            api.delete(&format!("stories/{id}"))?;
            Ok(format!("已删除用户故事 {id}"))
        }
    }
}

#[cfg(test)]
mod tests {
    use super::merge_scope;
    use serde_json::json;

    #[test]
    fn merge_scope_adds_top_level_fields() {
        let mut body = json!({"name":"n","label":"l","story":{},"criteria":[]});
        merge_scope(
            &mut body,
            Some("qtcloud".into()),
            Some("qtcloud-course".into()),
        )
        .unwrap();
        assert_eq!(body["business"], "qtcloud");
        assert_eq!(body["product"], "qtcloud-course");
    }

    #[test]
    fn merge_scope_rejects_non_object() {
        let mut body = json!([1, 2]);
        assert!(merge_scope(&mut body, None, None).is_err());
    }
}
