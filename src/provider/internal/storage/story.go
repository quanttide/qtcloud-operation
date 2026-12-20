// Package storage 提供用户故事数据的存管。
package storage

import (
	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/repo"
	quanttide_operation "github.com/quanttide/quanttide-operation-toolkit/packages/go/pkg"
)

// StoryStore 是用户故事仓储，底层用 quanttide-core 的泛型集合。
//
// 实体为产品运营标准库的 quanttide_operation.Story，仓储只依赖其 JSON 字段 "id"。
type StoryStore struct {
	col *repo.Collection[quanttide_operation.Story]
}

// NewStoryStore 在给定持久层上建用户故事集合。
func NewStoryStore(st repo.Storage) *StoryStore {
	return &StoryStore{col: repo.NewCollection[quanttide_operation.Story](st, "stories")}
}

// List 返回全部用户故事。
func (s *StoryStore) List() ([]*quanttide_operation.Story, error) { return s.col.List() }

// Get 按 ID 取用户故事。
func (s *StoryStore) Get(id string) (*quanttide_operation.Story, error) { return s.col.Get(id) }

// Create 新建用户故事，ID 由仓储生成。
func (s *StoryStore) Create(v *quanttide_operation.Story) (*quanttide_operation.Story, error) {
	return s.col.Create(v)
}

// Update 覆盖已存在用户故事。
func (s *StoryStore) Update(id string, v *quanttide_operation.Story) (*quanttide_operation.Story, error) {
	return s.col.Update(id, v)
}

// Delete 删除用户故事。
func (s *StoryStore) Delete(id string) error { return s.col.Delete(id) }
