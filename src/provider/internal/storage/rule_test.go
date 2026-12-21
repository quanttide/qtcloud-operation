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
	if n != 7 {
		t.Fatalf("默认规则条数 = %d，期望 7（反馈 3、故事 3、关联 1）", n)
	}

	// 已有规则时不覆盖。
	if n, err = rs.SeedDefaults(); err != nil || n != 0 {
		t.Fatalf("二次 SeedDefaults = (%d, %v)，期望 (0, nil)", n, err)
	}

	if items, err := rs.List(); err != nil || len(items) != 7 {
		t.Fatalf("List = (%d, %v)，期望 7", len(items), err)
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
	if err != nil || len(items) != 7 {
		t.Fatalf("重开后 List = (%d, %v)，期望 7", len(items), err)
	}
}
