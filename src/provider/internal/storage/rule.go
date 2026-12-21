// Package storage 提供质检规则数据的存管。
package storage

import (
	"time"

	"github.com/quanttide/qtcloud-operation-provider/internal/quality"
	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/repo"
)

// RuleRecord 是质检规则的平台记录，按 target 区分反馈、用户故事、关联三类规则。
//
// 规则是共享标准，不是个人提交的事实；审计四键记录谁在什么时候改过。
type RuleRecord struct {
	ID       string           `json:"id"`
	Target   string           `json:"target"`
	Key      string           `json:"key"`
	Title    string           `json:"title"`
	Question string           `json:"question"`
	Severity quality.Severity `json:"severity"`

	CreatedBy string `json:"created_by"`
	UpdatedBy string `json:"updated_by"`
	CreatedAt string `json:"created_at"`
	UpdatedAt string `json:"updated_at"`
}

// RuleStorage 是质检规则仓储，底层用 quanttide-core 的泛型集合，随现有存储驱动落到 OSS。
type RuleStorage struct {
	col *repo.Collection[RuleRecord]
}

// NewRuleStorage 在给定持久层上建质检规则集合。
func NewRuleStorage(st repo.Storage) *RuleStorage {
	return &RuleStorage{col: repo.NewCollection[RuleRecord](st, "rules")}
}

// List 返回全部质检规则。
func (s *RuleStorage) List() ([]*RuleRecord, error) { return s.col.List() }

// ListByTarget 返回指定对象层的质检规则。
func (s *RuleStorage) ListByTarget(target string) ([]*RuleRecord, error) {
	items, err := s.col.List()
	if err != nil {
		return nil, err
	}
	out := make([]*RuleRecord, 0, len(items))
	for _, item := range items {
		if item.Target == target {
			out = append(out, item)
		}
	}
	return out, nil
}

// Get 按 ID 取质检规则。
func (s *RuleStorage) Get(id string) (*RuleRecord, error) { return s.col.Get(id) }

// Create 新建质检规则，ID 由仓储生成。
func (s *RuleStorage) Create(v *RuleRecord) (*RuleRecord, error) { return s.col.Create(v) }

// Update 覆盖已存在质检规则。
func (s *RuleStorage) Update(id string, v *RuleRecord) (*RuleRecord, error) {
	return s.col.Update(id, v)
}

// Delete 删除质检规则。
func (s *RuleStorage) Delete(id string) error { return s.col.Delete(id) }

// ruleAuditZone 固定东八区，与反馈、故事的审计时间保持一致。
var ruleAuditZone = time.FixedZone("CST", 8*60*60)

// ruleAuditStamp 返回规则审计时间。
func ruleAuditStamp() string { return time.Now().In(ruleAuditZone).Format(time.RFC3339) }

// SeedDefaults 在规则集合为空时写入三类默认规则，返回本次写入条数。
//
// 只在集合为空时播种：已有规则（包括被人改过的）一律不覆盖，后续增删改都以存储里的记录为准。
func (s *RuleStorage) SeedDefaults() (int, error) {
	items, err := s.List()
	if err != nil {
		return 0, err
	}
	if len(items) > 0 {
		return 0, nil
	}
	now := ruleAuditStamp()
	records := make([]*RuleRecord, 0)
	for _, r := range quality.DefaultFeedbackRules() {
		records = append(records, &RuleRecord{
			Target: quality.TargetFeedback, Key: r.Key, Title: r.Title, Question: r.Question, Severity: r.Severity,
			CreatedAt: now, UpdatedAt: now,
		})
	}
	for _, r := range quality.DefaultStoryRules() {
		records = append(records, &RuleRecord{
			Target: quality.TargetStory, Key: r.Key, Title: r.Title, Question: r.Question, Severity: r.Severity,
			CreatedAt: now, UpdatedAt: now,
		})
	}
	for _, r := range quality.DefaultRelationRules() {
		records = append(records, &RuleRecord{
			Target: quality.TargetRelation, Key: r.Key, Title: r.Title, Question: r.Question, Severity: r.Severity,
			CreatedAt: now, UpdatedAt: now,
		})
	}
	count := 0
	for _, rec := range records {
		if _, err := s.col.Create(rec); err != nil {
			return count, err
		}
		count++
	}
	return count, nil
}

// FeedbackRules 把存储里的反馈规则转成质检包使用的规则集。
func (s *RuleStorage) FeedbackRules() ([]quality.FeedbackRule, error) {
	items, err := s.ListByTarget(quality.TargetFeedback)
	if err != nil {
		return nil, err
	}
	out := make([]quality.FeedbackRule, 0, len(items))
	for _, it := range items {
		out = append(out, quality.FeedbackRule{
			Key: it.Key, Title: it.Title, Question: it.Question, Severity: it.Severity,
		})
	}
	return out, nil
}

// StoryRules 把存储里的用户故事规则转成质检包使用的规则集。
func (s *RuleStorage) StoryRules() ([]quality.StoryRule, error) {
	items, err := s.ListByTarget(quality.TargetStory)
	if err != nil {
		return nil, err
	}
	out := make([]quality.StoryRule, 0, len(items))
	for _, it := range items {
		out = append(out, quality.StoryRule{
			Key: it.Key, Title: it.Title, Question: it.Question, Severity: it.Severity,
		})
	}
	return out, nil
}

// RelationRules 把存储里的关联规则转成质检包使用的规则集。
func (s *RuleStorage) RelationRules() ([]quality.RelationRule, error) {
	items, err := s.ListByTarget(quality.TargetRelation)
	if err != nil {
		return nil, err
	}
	out := make([]quality.RelationRule, 0, len(items))
	for _, it := range items {
		out = append(out, quality.RelationRule{
			Key: it.Key, Title: it.Title, Question: it.Question, Severity: it.Severity,
		})
	}
	return out, nil
}
