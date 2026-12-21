// Package storage 提供质检规则数据的存管。
package storage

import (
	"crypto/sha1"
	"fmt"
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

// SeedDefaults 给没有规则的 target 补上默认规则，返回本次写入条数。
//
// 只在某个 target 一条规则都没有时播种：改过的、删剩的都不覆盖，后续增删改都以
// 存储里的记录为准；新增 target（如 map）上线时也能补进已有集合。
func (s *RuleStorage) SeedDefaults() (int, error) {
	items, err := s.List()
	if err != nil {
		return 0, err
	}
	has := make(map[string]bool, len(items))
	for _, it := range items {
		has[it.Target] = true
	}

	now := ruleAuditStamp()
	records := make([]*RuleRecord, 0)
	addFeedback := func() {
		for _, r := range quality.DefaultFeedbackRules() {
			records = append(records, &RuleRecord{
				Target: quality.TargetFeedback, Key: r.Key, Title: r.Title, Question: r.Question, Severity: r.Severity,
				CreatedAt: now, UpdatedAt: now,
			})
		}
	}
	addStory := func() {
		for _, r := range quality.DefaultStoryRules() {
			records = append(records, &RuleRecord{
				Target: quality.TargetStory, Key: r.Key, Title: r.Title, Question: r.Question, Severity: r.Severity,
				CreatedAt: now, UpdatedAt: now,
			})
		}
	}
	addRelation := func() {
		for _, r := range quality.DefaultRelationRules() {
			records = append(records, &RuleRecord{
				Target: quality.TargetRelation, Key: r.Key, Title: r.Title, Question: r.Question, Severity: r.Severity,
				CreatedAt: now, UpdatedAt: now,
			})
		}
	}
	addMap := func() {
		for _, r := range quality.DefaultMapRules() {
			records = append(records, &RuleRecord{
				Target: quality.TargetMap, Key: r.Key, Title: r.Title, Question: r.Question, Severity: r.Severity,
				CreatedAt: now, UpdatedAt: now,
			})
		}
	}
	for _, w := range []struct {
		target string
		add    func()
	}{
		{quality.TargetFeedback, addFeedback},
		{quality.TargetStory, addStory},
		{quality.TargetRelation, addRelation},
		{quality.TargetMap, addMap},
	} {
		if !has[w.target] {
			w.add()
		}
	}

	count := 0
	for _, rec := range records {
		// 固定 id：同一 target+key 永远落到同一条记录，两个实例同时启动播种
		// 也不会插出重复规则。
		rec.ID = seedRuleID(rec.Target, rec.Key)
		if err := s.col.Put(rec.ID, rec); err != nil {
			return count, err
		}
		count++
	}
	return count, nil
}

// seedRuleID 把 target 与 key 派生为固定的 UUID v5，用作默认规则记录的 id。
func seedRuleID(target, key string) string {
	sum := sha1.Sum([]byte(target + "/" + key))
	b := sum[:16]
	b[6] = (b[6] & 0x0f) | 0x50
	b[8] = (b[8] & 0x3f) | 0x80
	return fmt.Sprintf("%x-%x-%x-%x-%x", b[0:4], b[4:6], b[6:8], b[8:10], b[10:16])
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

// MapRules 把存储里的用户故事地图规则转成质检包使用的规则集。
func (s *RuleStorage) MapRules() ([]quality.MapRule, error) {
	items, err := s.ListByTarget(quality.TargetMap)
	if err != nil {
		return nil, err
	}
	out := make([]quality.MapRule, 0, len(items))
	for _, it := range items {
		out = append(out, quality.MapRule{
			Key: it.Key, Title: it.Title, Question: it.Question, Severity: it.Severity,
		})
	}
	return out, nil
}
