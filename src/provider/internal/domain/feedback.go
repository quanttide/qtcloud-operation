// Package domain 定义量潮产品运营云的领域模型。
package domain

// Feedback 是运营反馈实体。
//
// id 由仓储生成；created_at / updated_at / created_by / updated_by 由服务端写回，
// 不接受客户端直接指定。
type Feedback struct {
	ID          string `json:"id"`
	Title       string `json:"title"`
	Description string `json:"description"`
	Content     string `json:"content"`
	CreatedAt   string `json:"created_at"`
	UpdatedAt   string `json:"updated_at"`
	CreatedBy   string `json:"created_by"`
	UpdatedBy   string `json:"updated_by"`
}
