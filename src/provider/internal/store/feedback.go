// Package store 提供反馈数据的仓储。
package store

import (
	"sort"

	"github.com/quanttide/qtcloud-operation-provider/internal/domain"
	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/repo"
)

// FeedbackStore 是反馈仓储，底层用 quanttide-core 的泛型集合。
type FeedbackStore struct {
	col *repo.Collection[domain.Feedback]
}

// NewFeedbackStore 在给定持久层上建反馈集合。
func NewFeedbackStore(st repo.Storage) *FeedbackStore {
	return &FeedbackStore{col: repo.NewCollection[domain.Feedback](st, "feedbacks")}
}

// List 返回全部反馈，按更新时间倒序（同刻按 ID 倒序），最新在前。
func (s *FeedbackStore) List() ([]*domain.Feedback, error) {
	items, err := s.col.List()
	if err != nil {
		return nil, err
	}
	sort.SliceStable(items, func(i, j int) bool {
		if items[i].UpdatedAt == items[j].UpdatedAt {
			return items[i].ID > items[j].ID
		}
		return items[i].UpdatedAt > items[j].UpdatedAt
	})
	return items, nil
}

// Get 按 ID 取反馈。
func (s *FeedbackStore) Get(id string) (*domain.Feedback, error) { return s.col.Get(id) }

// Create 新建反馈，ID 由仓储生成。
func (s *FeedbackStore) Create(v *domain.Feedback) (*domain.Feedback, error) { return s.col.Create(v) }

// Update 覆盖已存在反馈。
func (s *FeedbackStore) Update(id string, v *domain.Feedback) (*domain.Feedback, error) {
	return s.col.Update(id, v)
}

// Delete 删除反馈。
func (s *FeedbackStore) Delete(id string) error { return s.col.Delete(id) }
