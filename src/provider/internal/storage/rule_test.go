package storage_test

import (
	"testing"

	corestorage "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/storage"

	"github.com/quanttide/qtcloud-operation-provider/internal/storage"
)

func TestRuleStorageSeedDefaultsAndPersist(t *testing.T) {
	dir := t.TempDir()
	st, err := corestorage.New(corestorage.Config{Driver: "file", Path: dir})
	if err != nil {
		t.Fatalf("storage init: %v", err)
	}

	rs := storage.NewRuleStorage(st)
	n, err := rs.SeedDefaults()
	if err != nil {
		t.Fatalf("SeedDefaults: %v", err)
	}
	if n != 9 {
		t.Fatalf("默认规则条数 = %d，期望 9（反馈 3、故事 3、关联 1、地图 2）", n)
	}

	// 已有规则时不覆盖。
	if n, err = rs.SeedDefaults(); err != nil || n != 0 {
		t.Fatalf("二次 SeedDefaults = (%d, %v)，期望 (0, nil)", n, err)
	}

	if items, err := rs.List(); err != nil || len(items) != 9 {
		t.Fatalf("List = (%d, %v)，期望 9", len(items), err)
	}
	feedback, err := rs.FeedbackRules()
	if err != nil || len(feedback) != 3 {
		t.Fatalf("FeedbackRules = (%d, %v)，期望 3", len(feedback), err)
	}
	if feedback[0].Severity != "hard" || feedback[0].Key == "" {
		t.Errorf("反馈规则字段不对：%+v", feedback[0])
	}
	story, err := rs.StoryRules()
	if err != nil || len(story) != 3 {
		t.Fatalf("StoryRules = (%d, %v)，期望 3", len(story), err)
	}
	relation, err := rs.RelationRules()
	if err != nil || len(relation) != 1 {
		t.Fatalf("RelationRules = (%d, %v)，期望 1", len(relation), err)
	}
	if relation[0].Key != "relation.support" {
		t.Errorf("关联规则 key = %q", relation[0].Key)
	}
	maps, err := rs.MapRules()
	if err != nil || len(maps) != 2 {
		t.Fatalf("MapRules = (%d, %v)，期望 2", len(maps), err)
	}
	if maps[0].Key != "map.journey-axis" {
		t.Errorf("地图规则 key = %q", maps[0].Key)
	}

	// 换一个存储实例同一目录，规则仍在（落盘不随实例丢）。
	if err := st.Close(); err != nil {
		t.Fatalf("close: %v", err)
	}
	st2, err := corestorage.New(corestorage.Config{Driver: "file", Path: dir})
	if err != nil {
		t.Fatalf("storage reopen: %v", err)
	}
	t.Cleanup(func() { _ = st2.Close() })
	rs2 := storage.NewRuleStorage(st2)
	items, err := rs2.List()
	if err != nil || len(items) != 9 {
		t.Fatalf("重开后 List = (%d, %v)，期望 9", len(items), err)
	}
}

// 新 target 上线时能补进已有集合，但不会覆盖别的 target 的规则。
func TestRuleStorageSeedFillsMissingTargetOnly(t *testing.T) {
	st, err := corestorage.New(corestorage.Config{Driver: "file", Path: t.TempDir()})
	if err != nil {
		t.Fatalf("storage init: %v", err)
	}
	t.Cleanup(func() { _ = st.Close() })
	rs := storage.NewRuleStorage(st)

	// 先只建一条反馈规则，模拟线上早于地图的存量集合。
	if _, err := rs.Create(&storage.RuleRecord{
		Target: "feedback", Key: "feedback.only", Title: "存量", Question: "行吗？", Severity: "hard",
	}); err != nil {
		t.Fatalf("Create: %v", err)
	}

	n, err := rs.SeedDefaults()
	if err != nil {
		t.Fatalf("SeedDefaults: %v", err)
	}
	if n != 6 {
		t.Fatalf("补种条数 = %d，期望 6（故事 3、关联 1、地图 2，反馈不覆盖）", n)
	}
	if rules, err := rs.FeedbackRules(); err != nil || len(rules) != 1 {
		t.Fatalf("反馈规则被覆盖：count=%d err=%v", len(rules), err)
	}
	if rules, err := rs.MapRules(); err != nil || len(rules) != 2 {
		t.Fatalf("地图规则未补：count=%d err=%v", len(rules), err)
	}
}
