pub mod feedback;
pub mod map;
pub mod relation;
pub mod rule;
pub mod story;

/// 审计信息合成一行：只列有值的键，存量记录未回填时不显示占位。
pub(crate) fn audit_line(
    created_by: &str,
    created_at: &str,
    updated_by: &str,
    updated_at: &str,
) -> Option<String> {
    let mut parts: Vec<String> = Vec::new();
    if !created_by.is_empty() {
        parts.push(format!("建档人 {created_by}"));
    }
    if !created_at.is_empty() {
        parts.push(format!("建档 {created_at}"));
    }
    if !updated_by.is_empty() {
        parts.push(format!("更新人 {updated_by}"));
    }
    if !updated_at.is_empty() {
        parts.push(format!("更新 {updated_at}"));
    }
    if parts.is_empty() {
        None
    } else {
        Some(parts.join(" · "))
    }
}
