// Package storage 提供用户故事数据的存管。
package storage

import (
	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/repo"
	quanttide_operation "github.com/quanttide/quanttide-operation-toolkit/packages/go/pkg"
)

// StoryRecord 是平台记录：标准库 Story 加业务/产品标记。
//
// 业务与产品是平台层元数据，不进标准库、不进规格；划分范围未定，取自由字符串，
// 空值时不出现在 JSON 里（omitempty），存量记录读出来也不带。
type StoryRecord struct {
	quanttide_operation.Story
	Business string `json:"business,omitempty"`
	Product  string `json:"product,omitempty"`
}

// StoryStore 是用户故事仓储，底层用 quanttide-core 的泛型集合。
type StoryStore struct {
	col *repo.Collection[StoryRecord]
}

// NewStoryStore 在给定持久层上建用户故事集合。
func NewStoryStore(st repo.Storage) *StoryStore {
	return &StoryStore{col: repo.NewCollection[StoryRecord](st, "stories")}
}

// List 返回全部用户故事。
func (s *StoryStore) List() ([]*StoryRecord, error) { return s.col.List() }

// Get 按 ID 取用户故事。
func (s *StoryStore) Get(id string) (*StoryRecord, error) { return s.col.Get(id) }

// Create 新建用户故事，ID 由仓储生成。
func (s *StoryStore) Create(v *StoryRecord) (*StoryRecord, error) { return s.col.Create(v) }

// Update 覆盖已存在用户故事。
func (s *StoryStore) Update(id string, v *StoryRecord) (*StoryRecord, error) {
	return s.col.Update(id, v)
}

// Delete 删除用户故事。
func (s *StoryStore) Delete(id string) error { return s.col.Delete(id) }
