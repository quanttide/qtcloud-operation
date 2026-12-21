use clap::Subcommand;
use serde_json::{json, Value};

use crate::api::ApiClient;
use crate::commands::audit_line;

/// 质检规则子命令：对齐 provider `/rules`，规则按 feedback／story／relation／map 四层存放。
#[derive(Subcommand)]
pub enum RuleCmd {
    /// 列出质检规则
    List {
        /// 按对象层过滤：feedback、story、relation 或 map
        #[arg(long)]
        target: Option<String>,
    },
    /// 查看质检规则详情
    Get {
        /// 规则 ID
        id: String,
    },
    /// 新建质检规则
    Create {
        /// 对象层：feedback、story、relation 或 map
        #[arg(long)]
        target: String,
        /// 规则键（全局唯一）
        #[arg(long)]
        key: String,
        /// 规则标题
        #[arg(long)]
        title: String,
        /// 判定问题
        #[arg(long)]
        question: String,
        /// 处置力度：hard 或 soft（缺省 hard）
        #[arg(long)]
        severity: Option<String>,
    },
    /// 更新质检规则（整条替换可编辑字段，未给 severity 时回落到 hard）
    Update {
        /// 规则 ID
        id: String,
        /// 对象层：feedback、story、relation 或 map
        #[arg(long)]
        target: String,
        /// 规则键（全局唯一）
        #[arg(long)]
        key: String,
        /// 规则标题
        #[arg(long)]
        title: String,
        /// 判定问题
        #[arg(long)]
        question: String,
        /// 处置力度：hard 或 soft（缺省 hard）
        #[arg(long)]
        severity: Option<String>,
    },
    /// 删除质检规则
    Delete {
        /// 规则 ID
        id: String,
    },
}

fn text<'a>(v: &'a Value, key: &str) -> &'a str {
    v.get(key).and_then(Value::as_str).unwrap_or("")
}

fn rule_body(
    target: String,
    key: String,
    title: String,
    question: String,
    severity: Option<String>,
) -> Value {
    let mut body = json!({
        "target": target,
        "key": key,
        "title": title,
        "question": question,
    });
    if let Some(s) = severity {
        body["severity"] = json!(s);
    }
    body
}

fn rule_audit_line(v: &Value) -> Option<String> {
    audit_line(
        text(v, "created_by"),
        text(v, "created_at"),
        text(v, "updated_by"),
        text(v, "updated_at"),
    )
}

pub fn run(api: &ApiClient, cmd: RuleCmd) -> Result<String, String> {
    match cmd {
        RuleCmd::List { target } => {
            let resource = match target {
                Some(t) => format!("rules?target={t}"),
                None => "rules".to_string(),
            };
            let list = api.get(&resource)?;
            let arr = list.as_array().ok_or("响应不是数组")?;
            if arr.is_empty() {
                return Ok("暂无规则".to_string());
            }
            let mut out = String::from("ID\ttarget\tkey\tseverity\ttitle\n");
            for v in arr {
                out.push_str(&format!(
                    "{}\t{}\t{}\t{}\t{}\n",
                    text(v, "id"),
                    text(v, "target"),
                    text(v, "key"),
                    text(v, "severity"),
                    text(v, "title")
                ));
            }
            Ok(out.trim_end().to_string())
        }
        RuleCmd::Get { id } => {
            let v = api.get(&format!("rules/{id}"))?;
            let mut out = format!(
                "{}\n\ntarget：{}\nkey：{}\ntitle：{}\nquestion：{}\nseverity：{}",
                text(&v, "id"),
                text(&v, "target"),
                text(&v, "key"),
                text(&v, "title"),
                text(&v, "question"),
                text(&v, "severity"),
            );
            if let Some(meta) = rule_audit_line(&v) {
                out.push_str("\n\n");
                out.push_str(&meta);
            }
            Ok(out)
        }
        RuleCmd::Create {
            target,
            key,
            title,
            question,
            severity,
        } => {
            let body = rule_body(target, key, title, question, severity);
            let v = api.post("rules", &body)?;
            Ok(format!("已创建规则 {}", text(&v, "id")))
        }
        RuleCmd::Update {
            id,
            target,
            key,
            title,
            question,
            severity,
        } => {
            let body = rule_body(target, key, title, question, severity);
            let v = api.put(&format!("rules/{id}"), &body)?;
            let rid = match text(&v, "id") {
                "" => id,
                s => s.to_string(),
            };
            Ok(format!("已更新规则 {rid}"))
        }
        RuleCmd::Delete { id } => {
            api.delete(&format!("rules/{id}"))?;
            Ok(format!("已删除规则 {id}"))
        }
    }
}

#[cfg(test)]
mod tests {
    use super::rule_body;

    #[test]
    fn includes_severity_when_given() {
        let body = rule_body(
            "feedback".into(),
            "feedback.test".into(),
            "测试规则".into(),
            "这条规则成立吗？".into(),
            Some("soft".into()),
        );
        assert_eq!(body["severity"], "soft");
    }

    #[test]
    fn omits_severity_when_absent() {
        let body = rule_body(
            "story".into(),
            "story.test".into(),
            "测试规则".into(),
            "这条规则成立吗？".into(),
            None,
        );
        assert!(body.get("severity").is_none());
    }
}
