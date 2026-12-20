use clap::Subcommand;
use serde_json::json;

use quanttide_operation::FeedbackToStory;

use crate::api::ApiClient;
use crate::commands::audit_line;

/// 反馈—用户故事关联子命令：对齐标准库 `quanttide_operation::FeedbackToStory`。
///
/// 没有 update：关联的内容就是两端引用，改哪一头都等于断一条连一条。
#[derive(Subcommand)]
pub enum RelationCmd {
    /// 列出关联
    List,
    /// 查看关联详情
    Get {
        /// 关联 ID
        id: String,
    },
    /// 建立关联（两头都必须已建档）
    Create {
        /// 反馈 ID
        #[arg(long)]
        feedback: String,
        /// 用户故事 ID
        #[arg(long)]
        story: String,
    },
    /// 断开关联（不删反馈与故事）
    Delete {
        /// 关联 ID
        id: String,
    },
}

fn into_relation(v: &serde_json::Value) -> Result<FeedbackToStory, String> {
    serde_json::from_value(v.clone()).map_err(|e| format!("关联格式不符: {e}"))
}

fn relation_audit_line(r: &FeedbackToStory) -> Option<String> {
    audit_line(&r.created_by, &r.created_at, &r.updated_by, &r.updated_at)
}

pub fn run(api: &ApiClient, cmd: RelationCmd) -> Result<String, String> {
    match cmd {
        RelationCmd::List => {
            let list = api.get("relations")?;
            let arr = list.as_array().ok_or("响应不是数组")?;
            if arr.is_empty() {
                return Ok("暂无关联".to_string());
            }
            let mut out = String::from("ID\tfeedback\tstory\n");
            for v in arr {
                let r = into_relation(v)?;
                out.push_str(&format!("{}\t{}\t{}\n", r.id, r.feedback_id, r.story_id));
            }
            Ok(out.trim_end().to_string())
        }
        RelationCmd::Get { id } => {
            let v = api.get(&format!("relations/{id}"))?;
            let r = into_relation(&v)?;
            let mut out = format!("{}\n\n反馈 {}\n故事 {}", r.id, r.feedback_id, r.story_id);
            if let Some(meta) = relation_audit_line(&r) {
                out.push_str("\n\n");
                out.push_str(&meta);
            }
            Ok(out)
        }
        RelationCmd::Create { feedback, story } => {
            let body = json!({ "feedback_id": feedback, "story_id": story });
            let v = api.post("relations", &body)?;
            let r = into_relation(&v)?;
            Ok(format!("已建立关联 {}", r.id))
        }
        RelationCmd::Delete { id } => {
            api.delete(&format!("relations/{id}"))?;
            Ok(format!("已断开关联 {id}"))
        }
    }
}

#[cfg(test)]
mod tests {
    use super::{into_relation, relation_audit_line};
    use quanttide_operation::FeedbackToStory;

    #[test]
    fn parses_relation_with_audit_fields() {
        let v = serde_json::json!({
            "id": "r1",
            "feedback_id": "f1",
            "story_id": "s1",
            "created_by": "u1",
            "updated_by": "u1",
            "created_at": "2026-12-21T10:00:00+08:00",
            "updated_at": "2026-12-21T10:00:00+08:00"
        });
        let r = into_relation(&v).expect("七字段应能解析");
        assert_eq!(r.feedback_id, "f1");
        assert_eq!(r.story_id, "s1");
    }

    #[test]
    fn audit_line_skips_empty_keys() {
        let empty = FeedbackToStory {
            id: "r1".to_string(),
            feedback_id: "f1".to_string(),
            story_id: "s1".to_string(),
            created_by: String::new(),
            updated_by: String::new(),
            created_at: String::new(),
            updated_at: String::new(),
        };
        assert_eq!(relation_audit_line(&empty), None);
    }
}
