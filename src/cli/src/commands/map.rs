use clap::Subcommand;
use serde_json::{json, Value};

use quanttide_operation::StoryMap;

use crate::api::ApiClient;

/// 用户故事地图子命令：对齐标准库 `quanttide_operation::StoryMap`，输入直接吃 JSON。
#[derive(Subcommand)]
pub enum MapCmd {
    /// 列出用户故事地图
    List,
    /// 查看用户故事地图详情
    Get {
        /// 用户故事地图 ID
        id: String,
    },
    /// 新建用户故事地图（请求体为 JSON）
    Create {
        /// 用户故事地图 JSON（journeys / placements）
        #[arg(long)]
        json: String,
        /// 业务标记（一范围一图，必填）
        #[arg(long)]
        business: Option<String>,
        /// 产品标记（一范围一图，必填）
        #[arg(long)]
        product: Option<String>,
    },
    /// 更新用户故事地图（请求体为 JSON）
    Update {
        /// 用户故事地图 ID
        id: String,
        /// 用户故事地图 JSON（整份 journeys / placements）
        #[arg(long)]
        json: String,
        /// 业务标记（一范围一图，必填）
        #[arg(long)]
        business: Option<String>,
        /// 产品标记（一范围一图，必填）
        #[arg(long)]
        product: Option<String>,
    },
    /// 删除用户故事地图
    Delete {
        /// 用户故事地图 ID
        id: String,
    },
}

fn parse_json(raw: &str) -> Result<Value, String> {
    serde_json::from_str(raw).map_err(|e| format!("JSON 解析失败: {e}"))
}

fn merge_scope(
    body: &mut Value,
    business: Option<String>,
    product: Option<String>,
) -> Result<(), String> {
    let obj = body.as_object_mut().ok_or("地图 JSON 必须是对象")?;
    if let Some(b) = business {
        obj.insert("business".into(), json!(b));
    }
    if let Some(p) = product {
        obj.insert("product".into(), json!(p));
    }
    Ok(())
}

fn into_story_map(v: &Value) -> Result<StoryMap, String> {
    serde_json::from_value(v.clone()).map_err(|e| format!("用户故事地图格式不符: {e}"))
}

/// provider 规定一范围一图：缺业务或产品就地拒收，不等 400 回来。
fn require_scope(body: &Value) -> Result<(), String> {
    if text(body, "business").trim().is_empty() || text(body, "product").trim().is_empty() {
        return Err(
            "地图必须带 business 与 product（一范围一图）：用 --business、--product 指定，或在 JSON 里带上"
                .to_string(),
        );
    }
    Ok(())
}

fn text<'a>(v: &'a Value, key: &str) -> &'a str {
    v.get(key).and_then(Value::as_str).unwrap_or("")
}

pub fn run(api: &ApiClient, cmd: MapCmd) -> Result<String, String> {
    match cmd {
        MapCmd::List => {
            let list = api.get("maps")?;
            let arr = list.as_array().ok_or("响应不是数组")?;
            if arr.is_empty() {
                return Ok("暂无用户故事地图".to_string());
            }
            let mut out = String::from("ID\tbusiness\tproduct\tjourneys\tplacements\n");
            for v in arr {
                let map = into_story_map(v)?;
                out.push_str(&format!(
                    "{}\t{}\t{}\t{}\t{}\n",
                    map.id,
                    text(v, "business"),
                    text(v, "product"),
                    map.journeys.len(),
                    map.placements.len()
                ));
            }
            Ok(out.trim_end().to_string())
        }
        MapCmd::Get { id } => {
            let v = api.get(&format!("maps/{id}"))?;
            into_story_map(&v)?;
            serde_json::to_string_pretty(&v).map_err(|e| format!("响应不是合法 JSON: {e}"))
        }
        MapCmd::Create {
            json,
            business,
            product,
        } => {
            let mut body = parse_json(&json)?;
            merge_scope(&mut body, business, product)?;
            require_scope(&body)?;
            let v = api.post("maps", &body)?;
            let id = text(&v, "id");
            Ok(format!("已创建用户故事地图 {id}"))
        }
        MapCmd::Update {
            id,
            json,
            business,
            product,
        } => {
            let mut body = parse_json(&json)?;
            merge_scope(&mut body, business, product)?;
            require_scope(&body)?;
            let v = api.put(&format!("maps/{id}"), &body)?;
            let rid = match text(&v, "id") {
                "" => id,
                s => s.to_string(),
            };
            Ok(format!("已更新用户故事地图 {rid}"))
        }
        MapCmd::Delete { id } => {
            api.delete(&format!("maps/{id}"))?;
            Ok(format!("已删除用户故事地图 {id}"))
        }
    }
}

#[cfg(test)]
mod tests {
    use super::{into_story_map, merge_scope, require_scope};
    use serde_json::json;

    #[test]
    fn parses_story_map_with_scope_fields() {
        let v = json!({
            "id": "8a4c2e6f-1b3d-4a5c-9e7f-2d4b6c8e0a1f",
            "journeys": [
                {"id": "b3c1d2e4-5f6a-4b7c-8d9e-0f1a2b3c4d5e", "label": "收录反馈", "parent": null}
            ],
            "placements": [
                {"story_id": "75dd638b-4cc7-489f-b7bf-bb99269665e8", "journey_id": "b3c1d2e4-5f6a-4b7c-8d9e-0f1a2b3c4d5e"}
            ],
            "business": "qtcloud",
            "product": "qtcloud-course",
            "created_by": "u1",
            "updated_by": "u1",
            "created_at": "2026-12-21T18:40:00+08:00",
            "updated_at": "2026-12-21T18:40:00+08:00"
        });
        let map = into_story_map(&v).expect("地图形状应能解析");
        assert_eq!(map.id, "8a4c2e6f-1b3d-4a5c-9e7f-2d4b6c8e0a1f");
        assert_eq!(map.journeys.len(), 1);
        assert_eq!(map.placements.len(), 1);
    }

    #[test]
    fn merge_scope_adds_top_level_fields() {
        let mut body = json!({"journeys": [], "placements": []});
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

    #[test]
    fn require_scope_needs_both_fields() {
        let none = json!({"journeys": [], "placements": []});
        assert!(require_scope(&none).is_err());

        let only_business = json!({"business": "qtcloud"});
        assert!(require_scope(&only_business).is_err());

        let blank = json!({"business": "qtcloud", "product": "  "});
        assert!(require_scope(&blank).is_err());

        let both = json!({"business": "qtcloud", "product": "qtcloud-operation"});
        assert!(require_scope(&both).is_ok());
    }
}
