use clap::Subcommand;
use serde_json::json;

use crate::api::ApiClient;

/// 反馈子命令（对齐 provider Feedback 模型：id / title / description / content / 审计字段）。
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
        /// 标题
        #[arg(long)]
        title: String,
        /// 摘要
        #[arg(long)]
        description: String,
        /// 正文（默认空）
        #[arg(long, default_value = "")]
        content: String,
    },
    /// 局部更新反馈
    Update {
        /// 反馈 ID
        id: String,
        /// 新标题
        #[arg(long)]
        title: Option<String>,
        /// 新摘要
        #[arg(long)]
        description: Option<String>,
        /// 新正文
        #[arg(long)]
        content: Option<String>,
    },
    /// 删除反馈
    Delete {
        /// 反馈 ID
        id: String,
    },
    /// 从 Markdown 批量上传反馈：`### 标题` 作 title，其下首段作 description，content 留空
    Upload {
        /// Markdown 文件路径
        #[arg(long)]
        file: String,
    },
}

pub fn run(api: &ApiClient, cmd: FeedbackCmd) -> Result<String, String> {
    match cmd {
        FeedbackCmd::List => {
            let list = api.get("feedbacks")?;
            let arr = list.as_array().ok_or("响应不是数组")?;
            if arr.is_empty() {
                return Ok("暂无反馈".to_string());
            }
            let mut out = String::from("ID\ttitle\tcreated_by\n");
            for v in arr {
                out.push_str(&format!(
                    "{}\t{}\t{}\n",
                    v["id"].as_str().unwrap_or(""),
                    v["title"].as_str().unwrap_or(""),
                    v["created_by"].as_str().unwrap_or("")
                ));
            }
            Ok(out.trim_end().to_string())
        }
        FeedbackCmd::Get { id } => {
            let v = api.get(&format!("feedbacks/{id}"))?;
            Ok(format!(
                "{}\n{}\n\ncreated_by: {} · created_at: {}\nupdated_by: {} · updated_at: {}\n\n{}",
                v["id"].as_str().unwrap_or(""),
                v["title"].as_str().unwrap_or(""),
                v["created_by"].as_str().unwrap_or("-"),
                v["created_at"].as_str().unwrap_or("-"),
                v["updated_by"].as_str().unwrap_or("-"),
                v["updated_at"].as_str().unwrap_or("-"),
                v["content"].as_str().unwrap_or("")
            ))
        }
        FeedbackCmd::Create {
            title,
            description,
            content,
        } => {
            let body = json!({ "title": title, "description": description, "content": content });
            let v = api.post("feedbacks", &body)?;
            Ok(format!(
                "已创建反馈 {}（{}）",
                v["id"].as_str().unwrap_or(""),
                v["title"].as_str().unwrap_or("")
            ))
        }
        FeedbackCmd::Update {
            id,
            title,
            description,
            content,
        } => {
            let mut body = json!({});
            if let Some(t) = title {
                body["title"] = json!(t);
            }
            if let Some(d) = description {
                body["description"] = json!(d);
            }
            if let Some(c) = content {
                body["content"] = json!(c);
            }
            let v = api.put(&format!("feedbacks/{id}"), &body)?;
            Ok(format!(
                "已更新反馈 {}（{}）",
                v["id"].as_str().unwrap_or(""),
                v["title"].as_str().unwrap_or("")
            ))
        }
        FeedbackCmd::Delete { id } => {
            api.delete(&format!("feedbacks/{id}"))?;
            Ok(format!("已删除反馈 {id}"))
        }
        FeedbackCmd::Upload { file } => upload(api, &file),
    }
}

fn upload(api: &ApiClient, file: &str) -> Result<String, String> {
    let text = std::fs::read_to_string(file).map_err(|e| format!("读取 {file} 失败: {e}"))?;
    let items = parse_items(&text);
    if items.is_empty() {
        return Err(format!("{file} 中没有 `### 标题` 形式的条目"));
    }

    let mut created = 0;
    for (title, description) in items {
        let body = json!({ "title": title, "description": description, "content": "" });
        api.post("feedbacks", &body)?;
        created += 1;
    }
    Ok(format!("已上传 {created} 条反馈"))
}

/// 解析 Markdown：`### 标题` 作 title，其下首个段落作 description。
fn parse_items(md: &str) -> Vec<(String, String)> {
    let mut items: Vec<(String, String)> = Vec::new();
    let mut current: Option<(String, String)> = None;

    fn flush(cur: &mut Option<(String, String)>, items: &mut Vec<(String, String)>) {
        if let Some((title, desc)) = cur.take() {
            let desc = if desc.trim().is_empty() {
                title.clone()
            } else {
                desc
            };
            items.push((title, desc));
        }
    }

    for line in md.lines() {
        if let Some(title) = line.strip_prefix("### ") {
            flush(&mut current, &mut items);
            current = Some((title.trim().to_string(), String::new()));
        } else if line.starts_with('#') {
            // 一级/二级标题结束当前条目
            flush(&mut current, &mut items);
        } else if let Some((_, desc)) = current.as_mut() {
            let trimmed = line.trim();
            if desc.is_empty() && !trimmed.is_empty() {
                *desc = trimmed.to_string();
            }
        }
    }
    flush(&mut current, &mut items);
    items
}

#[cfg(test)]
mod tests {
    use super::parse_items;

    #[test]
    fn parses_level_three_headings() {
        let md = "## 组\n\n### 第一条\n\n第一条的说明。\n\n补充不应并入。\n\n### 第二条\n";
        let items = parse_items(md);
        assert_eq!(items.len(), 2);
        assert_eq!(items[0].0, "第一条");
        assert_eq!(items[0].1, "第一条的说明。");
        assert_eq!(items[1].0, "第二条");
        assert_eq!(items[1].1, "第二条");
    }
}
