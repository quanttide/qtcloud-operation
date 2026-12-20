// Package storage 提供反馈数据的存管。
package storage

import (
	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/repo"
	quanttide_operation "github.com/quanttide/quanttide-operation-toolkit/packages/go/pkg"
)

// FeedbackStore 是反馈仓储，底层用 quanttide-core 的泛型集合。
//
// 实体为产品运营标准库的 quanttide_operation.Feedback，仓储只依赖其 JSON 字段 "id"。
type FeedbackStore struct {
	col *repo.Collection[quanttide_operation.Feedback]
}

// NewFeedbackStore 在给定持久层上建反馈集合。
func NewFeedbackStore(st repo.Storage) *FeedbackStore {
	return &FeedbackStore{col: repo.NewCollection[quanttide_operation.Feedback](st, "feedbacks")}
}

// List 返回全部反馈。
func (s *FeedbackStore) List() ([]*quanttide_operation.Feedback, error) { return s.col.List() }

// Get 按 ID 取反馈。
func (s *FeedbackStore) Get(id string) (*quanttide_operation.Feedback, error) { return s.col.Get(id) }

// Create 新建反馈，ID 由仓储生成。
func (s *FeedbackStore) Create(v *quanttide_operation.Feedback) (*quanttide_operation.Feedback, error) {
	return s.col.Create(v)
}

// Update 覆盖已存在反馈。
func (s *FeedbackStore) Update(id string, v *quanttide_operation.Feedback) (*quanttide_operation.Feedback, error) {
	return s.col.Update(id, v)
}

// Delete 删除反馈。
func (s *FeedbackStore) Delete(id string) error { return s.col.Delete(id) }
