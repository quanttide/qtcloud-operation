// Package storage 提供反馈—用户故事关联数据的存管。
package storage

import (
	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/repo"
	quanttide_operation "github.com/quanttide/quanttide-operation-toolkit/packages/go/pkg"
)

// RelationStore 是反馈—用户故事关联仓储，底层用 quanttide-core 的泛型集合。
//
// 关联只连接两端，不带业务/产品标记：标记归反馈与故事本体，抄到关联上就是第二份事实。
type RelationStore struct {
	col *repo.Collection[quanttide_operation.FeedbackToStory]
}

// NewRelationStore 在给定持久层上建关联集合。
func NewRelationStore(st repo.Storage) *RelationStore {
	return &RelationStore{col: repo.NewCollection[quanttide_operation.FeedbackToStory](st, "relations")}
}

// List 返回全部关联。
func (s *RelationStore) List() ([]*quanttide_operation.FeedbackToStory, error) { return s.col.List() }

// Get 按 ID 取关联。
func (s *RelationStore) Get(id string) (*quanttide_operation.FeedbackToStory, error) {
	return s.col.Get(id)
}

// Create 新建关联，ID 由仓储生成。
func (s *RelationStore) Create(v *quanttide_operation.FeedbackToStory) (*quanttide_operation.FeedbackToStory, error) {
	return s.col.Create(v)
}

// Delete 删除关联。
func (s *RelationStore) Delete(id string) error { return s.col.Delete(id) }
