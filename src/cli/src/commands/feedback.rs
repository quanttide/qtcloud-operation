use clap::Subcommand;
use serde_json::json;

use quanttide_operation::Feedback;

use crate::api::ApiClient;

/// 反馈子命令（对齐产品运营标准库 `quanttide_operation::Feedback`：id / content）。
#[derive(Subcommand)]
pub enum FeedbackCmd {
    /// 列出反馈
    List,
    /// 查看反馈详情
    Get {
        /// 反馈 ID
        id: String,
    },
    /// 新建反馈
    Create {
        /// 反馈原话（正文）
        #[arg(long)]
        content: String,
    },
    /// 局部更新反馈
    Update {
        /// 反馈 ID
        id: String,
        /// 新的反馈原话
        #[arg(long)]
        content: Option<String>,
    },
    /// 删除反馈
    Delete {
        /// 反馈 ID
        id: String,
    },
    /// 从 Markdown 批量上传反馈：每个 `### 标题` 及其下正文合成一条原话
    Upload {
        /// Markdown 文件路径
        #[arg(long)]
        file: String,
    },
}

fn into_feedback(v: &serde_json::Value) -> Result<Feedback, String> {
    serde_json::from_value(v.clone()).map_err(|e| format!("反馈格式不符: {e}"))
}

pub fn run(api: &ApiClient, cmd: FeedbackCmd) -> Result<String, String> {
    match cmd {
        FeedbackCmd::List => {
            let list = api.get("feedbacks")?;
            let arr = list.as_array().ok_or("响应不是数组")?;
            if arr.is_empty() {
                return Ok("暂无反馈".to_string());
            }
            let mut out = String::from("ID\tcontent\n");
            for v in arr {
                let f = into_feedback(v)?;
                out.push_str(&format!("{}\t{}\n", f.id, excerpt(&f.content)));
            }
            Ok(out.trim_end().to_string())
        }
        FeedbackCmd::Get { id } => {
            let v = api.get(&format!("feedbacks/{id}"))?;
            let f = into_feedback(&v)?;
            let mut out = format!("{}\n\n{}", f.id, f.content);
            if let Some(meta) = audit_line(&f) {
                out.push_str("\n\n");
                out.push_str(&meta);
            }
            Ok(out)
        }
        FeedbackCmd::Create { content } => {
            let body = json!({ "content": content });
            let v = api.post("feedbacks", &body)?;
            let f = into_feedback(&v)?;
            Ok(format!("已创建反馈 {}", f.id))
        }
        FeedbackCmd::Update { id, content } => {
            let mut body = json!({});
            if let Some(c) = content {
                body["content"] = json!(c);
            }
            let v = api.put(&format!("feedbacks/{id}"), &body)?;
            let f = into_feedback(&v)?;
            Ok(format!("已更新反馈 {}", f.id))
        }
        FeedbackCmd::Delete { id } => {
            api.delete(&format!("feedbacks/{id}"))?;
            Ok(format!("已删除反馈 {id}"))
        }
        FeedbackCmd::Upload { file } => upload(api, &file),
    }
}

/// 审计信息合成一行：只列有值的键，存量记录未回填时不显示占位。
fn audit_line(f: &Feedback) -> Option<String> {
    let mut parts: Vec<String> = Vec::new();
    if !f.created_by.is_empty() {
        parts.push(format!("建档人 {}", f.created_by));
    }
    if !f.created_at.is_empty() {
        parts.push(format!("建档 {}", f.created_at));
    }
    if !f.updated_by.is_empty() {
        parts.push(format!("更新人 {}", f.updated_by));
    }
    if !f.updated_at.is_empty() {
        parts.push(format!("更新 {}", f.updated_at));
    }
    if parts.is_empty() {
        None
    } else {
        Some(parts.join(" · "))
    }
}

/// 取正文首个非空行并截断，供列表展示。
fn excerpt(content: &str) -> String {
    let first = content
        .lines()
        .find(|line| !line.trim().is_empty())
        .unwrap_or("")
        .trim();
    let mut out: String = first.chars().take(40).collect();
    if first.chars().count() > 40 {
        out.push('…');
    }
    out
}

fn upload(api: &ApiClient, file: &str) -> Result<String, String> {
    let text = std::fs::read_to_string(file).map_err(|e| format!("读取 {file} 失败: {e}"))?;
    let items = parse_items(&text);
    if items.is_empty() {
        return Err(format!("{file} 中没有 `### 标题` 形式的条目"));
    }

    let mut created = 0;
    for content in items {
        let body = json!({ "content": content });
        api.post("feedbacks", &body)?;
        created += 1;
    }
    Ok(format!("已上传 {created} 条反馈"))
}

/// 解析 Markdown：每个 `### 标题` 及其下正文合成一条反馈原话。
fn parse_items(md: &str) -> Vec<String> {
    let mut items: Vec<String> = Vec::new();
    let mut current: Option<Vec<String>> = None;

    fn flush(cur: &mut Option<Vec<String>>, items: &mut Vec<String>) {
        if let Some(lines) = cur.take() {
            let text = lines.join("\n");
            let text = text.trim();
            if !text.is_empty() {
                items.push(text.to_string());
            }
        }
    }

    for line in md.lines() {
        if let Some(title) = line.strip_prefix("### ") {
            flush(&mut current, &mut items);
            current = Some(vec![title.trim().to_string()]);
        } else if line.starts_with('#') {
            // 一级/二级标题结束当前条目
            flush(&mut current, &mut items);
        } else if let Some(lines) = current.as_mut() {
            lines.push(line.to_string());
        }
    }
    flush(&mut current, &mut items);
    items
}

#[cfg(test)]
mod tests {
    use super::{audit_line, into_feedback, parse_items};
    use quanttide_operation::Feedback;

    #[test]
    fn parses_level_three_headings() {
        let md = "## 组\n\n### 第一条\n\n第一条的说明。\n\n补充不应并入。\n\n### 第二条\n";
        let items = parse_items(md);
        assert_eq!(items.len(), 2);
        assert_eq!(items[0], "第一条\n\n第一条的说明。\n\n补充不应并入。");
        assert_eq!(items[1], "第二条");
    }

    #[test]
    fn parses_feedback_with_audit_fields() {
        let v = serde_json::json!({
            "id": "abc",
            "content": "原话",
            "created_by": "u1",
            "updated_by": "u1",
            "created_at": "2026-12-20T18:40:00+08:00",
            "updated_at": "2026-12-20T18:41:00+08:00"
        });
        let f = into_feedback(&v).expect("六字段应能解析");
        assert_eq!(f.id, "abc");
        assert_eq!(f.content, "原话");
        assert_eq!(f.created_at, "2026-12-20T18:40:00+08:00");
    }

    #[test]
    fn audit_line_skips_empty_keys() {
        let empty = Feedback {
            id: "abc".to_string(),
            content: "原话".to_string(),
            created_by: String::new(),
            updated_by: String::new(),
            created_at: String::new(),
            updated_at: String::new(),
        };
        assert_eq!(audit_line(&empty), None);

        let filled = Feedback {
            created_by: "u1".to_string(),
            created_at: "2026-12-20T18:40:00+08:00".to_string(),
            updated_by: String::new(),
            updated_at: "2026-12-20T18:41:00+08:00".to_string(),
            ..empty
        };
        assert_eq!(
            audit_line(&filled).as_deref(),
            Some("建档人 u1 · 建档 2026-12-20T18:40:00+08:00 · 更新 2026-12-20T18:41:00+08:00")
        );
    }
}
