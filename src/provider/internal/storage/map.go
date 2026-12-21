// Package storage 提供用户故事地图数据的存管。
package storage

import (
	"errors"

	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/repo"
	quanttide_operation "github.com/quanttide/quanttide-operation-toolkit/packages/go/pkg"
)

// MapRecord 是平台记录：标准库 StoryMap 加业务/产品标记。
//
// 业务与产品是平台层元数据，不进标准库、不进规格；划分范围未定，取自由字符串，
// 空值时不出现在 JSON 里（omitempty），存量记录读出来也不带。
type MapRecord struct {
	quanttide_operation.StoryMap
	Business string `json:"business,omitempty"`
	Product  string `json:"product,omitempty"`
}

// MapStore 是用户故事地图仓储，底层用 quanttide-core 的泛型集合。
type MapStore struct {
	col *repo.Collection[MapRecord]
}

// NewMapStore 在给定持久层上建用户故事地图集合。
func NewMapStore(st repo.Storage) *MapStore {
	return &MapStore{col: repo.NewCollection[MapRecord](st, "maps")}
}

// List 返回全部用户故事地图。
func (s *MapStore) List() ([]*MapRecord, error) { return s.col.List() }

// Get 按 ID 取用户故事地图。
func (s *MapStore) Get(id string) (*MapRecord, error) { return s.col.Get(id) }

// Create 新建用户故事地图。
//
// 标准库 StoryMap.Validate 要求地图 id 是 UUID，而 core 集合的 Create 会固定生成
// 32 位 hex；所以地图 id 由调用方生成后传入，这里用 Put 按该 id 落盘。
func (s *MapStore) Create(v *MapRecord) (*MapRecord, error) {
	if v.ID == "" {
		return nil, errors.New("storage: 地图 id 不能为空")
	}
	if err := s.col.Put(v.ID, v); err != nil {
		return nil, err
	}
	return s.col.Get(v.ID)
}

// Update 覆盖已存在用户故事地图。
func (s *MapStore) Update(id string, v *MapRecord) (*MapRecord, error) {
	return s.col.Update(id, v)
}

// Delete 删除用户故事地图。
func (s *MapStore) Delete(id string) error { return s.col.Delete(id) }
