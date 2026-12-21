package storage_test

import (
	"sync"
	"testing"

	corestorage "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/storage"

	"github.com/quanttide/qtcloud-operation-provider/internal/quality"
	"github.com/quanttide/qtcloud-operation-provider/internal/storage"
)

// hasRuleKey 判断规则集里有没有某个 key，不依赖列表顺序（规则 id 是 UUID）。
func hasRuleKey[T any](rules []T, key string, keyOf func(T) string) bool {
	for _, r := range rules {
		if keyOf(r) == key {
			return true
		}
	}
	return false
}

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
	if !hasRuleKey(relation, "relation.support", func(r quality.RelationRule) string { return r.Key }) {
		t.Errorf("关联规则缺 relation.support：%+v", relation)
	}
	maps, err := rs.MapRules()
	if err != nil || len(maps) != 2 {
		t.Fatalf("MapRules = (%d, %v)，期望 2", len(maps), err)
	}
	// 规则 id 是 UUID，列表顺序按 id 排，不按播种顺序：只断言键集合，不断言先后。
	for _, want := range []string{"map.journey-axis", "map.label-shape"} {
		if !hasRuleKey(maps, want, func(r quality.MapRule) string { return r.Key }) {
			t.Errorf("地图规则缺 %q：%+v", want, maps)
		}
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

// 两个实例同时启动播种：默认规则用固定 id，落成同一条记录，不出现重复键。
func TestRuleStorageSeedDefaultsIsConcurrentSafe(t *testing.T) {
	dir := t.TempDir()
	newStore := func() *storage.RuleStorage {
		st, err := corestorage.New(corestorage.Config{Driver: "file", Path: dir})
		if err != nil {
			t.Fatalf("storage init: %v", err)
		}
		t.Cleanup(func() { _ = st.Close() })
		return storage.NewRuleStorage(st)
	}

	stores := []*storage.RuleStorage{newStore(), newStore()}
	var wg sync.WaitGroup
	start := make(chan struct{})
	for _, rs := range stores {
		wg.Add(1)
		go func(rs *storage.RuleStorage) {
			defer wg.Done()
			<-start
			if _, err := rs.SeedDefaults(); err != nil {
				t.Errorf("SeedDefaults: %v", err)
			}
		}(rs)
	}
	close(start)
	wg.Wait()

	items, err := stores[0].List()
	if err != nil {
		t.Fatalf("List: %v", err)
	}
	if len(items) != 9 {
		t.Fatalf("并发播种后规则条数 = %d，期望 9", len(items))
	}
	seen := make(map[string]bool, len(items))
	for _, it := range items {
		key := it.Target + "/" + it.Key
		if seen[key] {
			t.Fatalf("重复规则：%s", key)
		}
		seen[key] = true
	}
}
