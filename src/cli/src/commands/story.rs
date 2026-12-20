use clap::Subcommand;
use serde_json::Value;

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
    },
    /// 更新用户故事（请求体为 JSON）
    Update {
        /// 故事 ID
        id: String,
        /// 用户故事 JSON
        #[arg(long)]
        json: String,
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

pub fn run(api: &ApiClient, cmd: StoryCmd) -> Result<String, String> {
    match cmd {
        StoryCmd::List => {
            let list = api.get("stories")?;
            let arr = list.as_array().ok_or("响应不是数组")?;
            if arr.is_empty() {
                return Ok("暂无用户故事".to_string());
            }
            let mut out = String::from("ID\tname\tlabel\n");
            for v in arr {
                let id = v.get("id").and_then(Value::as_str).unwrap_or("");
                let name = v.get("name").and_then(Value::as_str).unwrap_or("");
                let label = v.get("label").and_then(Value::as_str).unwrap_or("");
                out.push_str(&format!("{id}\t{name}\t{label}\n"));
            }
            Ok(out.trim_end().to_string())
        }
        StoryCmd::Get { id } => {
            let v = api.get(&format!("stories/{id}"))?;
            serde_json::to_string_pretty(&v).map_err(|e| format!("响应不是合法 JSON: {e}"))
        }
        StoryCmd::Create { json } => {
            let body = parse_json(&json)?;
            let v = api.post("stories", &body)?;
            let id = v.get("id").and_then(Value::as_str).unwrap_or("");
            Ok(format!("已创建用户故事 {id}"))
        }
        StoryCmd::Update { id, json } => {
            let body = parse_json(&json)?;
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
