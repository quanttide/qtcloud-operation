package handler_test

import (
	"context"
	"errors"
	"net/http"
	"strings"
	"sync"
	"testing"

	identity "github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
	corestorage "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/storage"
	quanttide_operation "github.com/quanttide/quanttide-operation-toolkit/packages/go/pkg"

	"github.com/quanttide/qtcloud-operation-provider/internal/handler"
	"github.com/quanttide/qtcloud-operation-provider/internal/quality"
	"github.com/quanttide/qtcloud-operation-provider/internal/storage"
)

// stubJudge 是可控的质检替身：按对象类型返回预设的违规或错误，并记录调用与收到的规则。
type stubJudge struct {
	mu                 sync.Mutex
	feedbackViolations []quality.Violation
	feedbackErr        error
	storyViolations    []quality.Violation
	storyErr           error
	relationViolations []quality.Violation
	relationErr        error
	lastFeedbackRules  []quality.FeedbackRule
	lastStoryRules     []quality.StoryRule
	lastRelationRules  []quality.RelationRule
	calls              map[string]int
}

func newStubJudge() *stubJudge {
	return &stubJudge{calls: make(map[string]int)}
}

func (s *stubJudge) record(kind string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.calls[kind]++
}

func (s *stubJudge) count(kind string) int {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.calls[kind]
}

func (s *stubJudge) feedbackRuleKeys() []string {
	s.mu.Lock()
	defer s.mu.Unlock()
	out := make([]string, 0, len(s.lastFeedbackRules))
	for _, r := range s.lastFeedbackRules {
		out = append(out, r.Key)
	}
	return out
}

func (s *stubJudge) ReviewFeedback(_ context.Context, _ string, rules []quality.FeedbackRule) ([]quality.Violation, error) {
	s.record("feedback")
	s.mu.Lock()
	defer s.mu.Unlock()
	s.lastFeedbackRules = rules
	return s.feedbackViolations, s.feedbackErr
}

func (s *stubJudge) ReviewStory(_ context.Context, _ quanttide_operation.Story, rules []quality.StoryRule) ([]quality.Violation, error) {
	s.record("story")
	s.mu.Lock()
	defer s.mu.Unlock()
	s.lastStoryRules = rules
	return s.storyViolations, s.storyErr
}

func (s *stubJudge) ReviewRelation(_ context.Context, _ quanttide_operation.Feedback, _ quanttide_operation.Story, rules []quality.RelationRule) ([]quality.Violation, error) {
	s.record("relation")
	s.mu.Lock()
	defer s.mu.Unlock()
	s.lastRelationRules = rules
	return s.relationViolations, s.relationErr
}

// newQualityServer 起一个反馈、故事、关联、规则路由齐全且接入质检替身的服务（关闭账号系统）。
func newQualityServer(t *testing.T, judge quality.Judge) (*http.ServeMux, *storage.RuleStorage) {
	t.Helper()
	st, err := corestorage.New(corestorage.Config{Driver: "file", Path: t.TempDir()})
	if err != nil {
		t.Fatalf("storage init: %v", err)
	}
	t.Cleanup(func() { _ = st.Close() })

	fb := storage.NewFeedbackStore(st)
	sty := storage.NewStoryStore(st)
	rules := storage.NewRuleStorage(st)
	if _, err := rules.SeedDefaults(); err != nil {
		t.Fatalf("seed rules: %v", err)
	}
	mux := http.NewServeMux()
	handler.NewFeedbackHandler(fb, rules, judge, nil, true).Register(mux)
	handler.NewStoryHandler(sty, rules, judge, nil, true).Register(mux)
	handler.NewRelationHandler(storage.NewRelationStore(st), fb, sty, rules, judge, nil, true).Register(mux)
	return mux, rules
}

// requireEmptyList 断言某个列表接口当前为空。
func requireEmptyList(t *testing.T, mux *http.ServeMux, path string) {
	t.Helper()
	w := request(t, mux, http.MethodGet, path, "")
	if w.Code != http.StatusOK || strings.TrimSpace(w.Body.String()) != "[]" {
		t.Fatalf("GET %s 应为空列表：status=%d body=%s", path, w.Code, w.Body.String())
	}
}

func containsKey(keys []string, want string) bool {
	for _, k := range keys {
		if k == want {
			return true
		}
	}
	return false
}

func TestQualityFeedbackCreateRejected(t *testing.T) {
	judge := newStubJudge()
	judge.feedbackViolations = []quality.Violation{{Rule: "feedback.judgement", Reason: "这是待办不是判断"}}
	mux, _ := newQualityServer(t, judge)

	w := request(t, mux, http.MethodPost, "/feedbacks", `{"content":"帮我写一份周报"}`)
	if w.Code != http.StatusUnprocessableEntity {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	if !strings.Contains(w.Body.String(), "quality_rejected") || !strings.Contains(w.Body.String(), "feedback.judgement") {
		t.Errorf("拒绝响应缺错误码或规则键：%s", w.Body.String())
	}
	requireEmptyList(t, mux, "/feedbacks")
}

func TestQualityFeedbackCreatePassesUsesStoredRules(t *testing.T) {
	judge := newStubJudge()
	mux, rules := newQualityServer(t, judge)

	custom := &storage.RuleRecord{
		Target: quality.TargetFeedback, Key: "feedback.custom", Title: "自定义规则",
		Question: "是自定义规则吗？", Severity: quality.SeverityHard,
	}
	if _, err := rules.Create(custom); err != nil {
		t.Fatalf("create rule: %v", err)
	}

	w := request(t, mux, http.MethodPost, "/feedbacks", `{"content":"这个页面不好用"}`)
	if w.Code != http.StatusCreated {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	if judge.count("feedback") != 1 {
		t.Errorf("质检调用次数 = %d，期望 1", judge.count("feedback"))
	}
	keys := judge.feedbackRuleKeys()
	if !containsKey(keys, "feedback.custom") || !containsKey(keys, "feedback.judgement") {
		t.Errorf("传给质检的规则不是存储里的当前规则：%v", keys)
	}
}

func TestQualityFeedbackUpdateRejected(t *testing.T) {
	judge := newStubJudge()
	mux, _ := newQualityServer(t, judge)

	created := request(t, mux, http.MethodPost, "/feedbacks", `{"content":"原话"}`)
	if created.Code != http.StatusCreated {
		t.Fatalf("建反馈 status = %d, body=%s", created.Code, created.Body.String())
	}
	id, _ := decodeObject(t, created)["id"].(string)

	judge.feedbackViolations = []quality.Violation{{Rule: "feedback.raw-shape", Reason: "改成了书面结论"}}
	w := request(t, mux, http.MethodPut, "/feedbacks/"+id, `{"content":"改过的结论"}`)
	if w.Code != http.StatusUnprocessableEntity {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	if !strings.Contains(w.Body.String(), "quality_rejected") || !strings.Contains(w.Body.String(), "feedback.raw-shape") {
		t.Errorf("拒绝响应缺错误码或规则键：%s", w.Body.String())
	}
	got := decodeObject(t, request(t, mux, http.MethodGet, "/feedbacks/"+id, ""))
	if got["content"] != "原话" {
		t.Errorf("被拒更新改动了内容：%v", got["content"])
	}
}

func TestQualityFeedbackUpdateWithoutContentSkipsJudge(t *testing.T) {
	judge := newStubJudge()
	mux, _ := newQualityServer(t, judge)

	created := request(t, mux, http.MethodPost, "/feedbacks", `{"content":"原话"}`)
	if created.Code != http.StatusCreated {
		t.Fatalf("建反馈 status = %d, body=%s", created.Code, created.Body.String())
	}
	id, _ := decodeObject(t, created)["id"].(string)
	before := judge.count("feedback")

	judge.feedbackViolations = []quality.Violation{{Rule: "feedback.judgement", Reason: "不应触发"}}
	w := request(t, mux, http.MethodPut, "/feedbacks/"+id, `{"business":"qtcloud","product":"qtcloud-course"}`)
	if w.Code != http.StatusOK {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	if judge.count("feedback") != before {
		t.Errorf("未传 content 不应调用质检：新增调用 %d 次", judge.count("feedback")-before)
	}
}

func TestQualityStoryCreateRejected(t *testing.T) {
	judge := newStubJudge()
	judge.storyViolations = []quality.Violation{{Rule: "story.three-parts", Reason: "why 与 what 重复"}}
	mux, _ := newQualityServer(t, judge)

	w := request(t, mux, http.MethodPost, "/stories", validStoryJSON)
	if w.Code != http.StatusUnprocessableEntity {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	if !strings.Contains(w.Body.String(), "quality_rejected") || !strings.Contains(w.Body.String(), "story.three-parts") {
		t.Errorf("拒绝响应缺错误码或规则键：%s", w.Body.String())
	}
	requireEmptyList(t, mux, "/stories")
}

func TestQualityStoryUpdateRejected(t *testing.T) {
	judge := newStubJudge()
	mux, _ := newQualityServer(t, judge)

	created := request(t, mux, http.MethodPost, "/stories", validStoryJSON)
	if created.Code != http.StatusCreated {
		t.Fatalf("建故事 status = %d, body=%s", created.Code, created.Body.String())
	}
	id, _ := decodeObject(t, created)["id"].(string)

	judge.storyViolations = []quality.Violation{{Rule: "story.criteria-decidable", Reason: "验收无法判定"}}
	updatedBody := strings.Replace(validStoryJSON, "新课衔接诊断", "改过的故事名", 1)
	w := request(t, mux, http.MethodPut, "/stories/"+id, updatedBody)
	if w.Code != http.StatusUnprocessableEntity {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	got := decodeObject(t, request(t, mux, http.MethodGet, "/stories/"+id, ""))
	if got["label"] != "新课衔接诊断" {
		t.Errorf("被拒更新改动了故事：%v", got["label"])
	}
}

func TestQualityRelationCreateRejected(t *testing.T) {
	judge := newStubJudge()
	mux, _ := newQualityServer(t, judge)

	f := request(t, mux, http.MethodPost, "/feedbacks", `{"content":"这个页面不好用"}`)
	if f.Code != http.StatusCreated {
		t.Fatalf("建反馈 status = %d, body=%s", f.Code, f.Body.String())
	}
	fid, _ := decodeObject(t, f)["id"].(string)

	s := request(t, mux, http.MethodPost, "/stories", validStoryJSON)
	if s.Code != http.StatusCreated {
		t.Fatalf("建故事 status = %d, body=%s", s.Code, s.Body.String())
	}
	sid, _ := decodeObject(t, s)["id"].(string)

	judge.relationViolations = []quality.Violation{{Rule: "relation.support", Reason: "故事主张在反馈中没有对应判断"}}
	w := request(t, mux, http.MethodPost, "/relations", `{"feedback_id":"`+fid+`","story_id":"`+sid+`"}`)
	if w.Code != http.StatusUnprocessableEntity {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	if !strings.Contains(w.Body.String(), "quality_rejected") || !strings.Contains(w.Body.String(), "relation.support") {
		t.Errorf("拒绝响应缺错误码或规则键：%s", w.Body.String())
	}
	requireEmptyList(t, mux, "/relations")
}

func TestQualityJudgeErrorRejectsWrite(t *testing.T) {
	judge := newStubJudge()
	judge.feedbackErr = errors.New("deepseek timeout")
	mux, _ := newQualityServer(t, judge)

	w := request(t, mux, http.MethodPost, "/feedbacks", `{"content":"原话"}`)
	if w.Code != http.StatusServiceUnavailable {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	if !strings.Contains(w.Body.String(), "quality_unavailable") {
		t.Errorf("错误码不是 quality_unavailable：%s", w.Body.String())
	}
	requireEmptyList(t, mux, "/feedbacks")
}

func TestQualityNotCalledForUnauthorizedUpdate(t *testing.T) {
	authSrv := authServer(t, map[string]string{
		"Bearer token-u1": "u1",
		"Bearer token-u2": "u2",
	})
	st, err := corestorage.New(corestorage.Config{Driver: "file", Path: t.TempDir()})
	if err != nil {
		t.Fatalf("storage init: %v", err)
	}
	t.Cleanup(func() { _ = st.Close() })

	judge := newStubJudge()
	fb := storage.NewFeedbackStore(st)
	rules := storage.NewRuleStorage(st)
	if _, err := rules.SeedDefaults(); err != nil {
		t.Fatalf("seed rules: %v", err)
	}
	mux := http.NewServeMux()
	handler.NewFeedbackHandler(fb, rules, judge, identity.New(authSrv.URL), false).Register(mux)

	created := doAuth(mux, http.MethodPost, "/feedbacks", "Bearer token-u1", `{"content":"原话"}`)
	if created.Code != http.StatusCreated {
		t.Fatalf("建反馈 status = %d, body=%s", created.Code, created.Body.String())
	}
	id, _ := decodeObject(t, created)["id"].(string)
	before := judge.count("feedback")

	w := doAuth(mux, http.MethodPut, "/feedbacks/"+id, "Bearer token-u2", `{"content":"改别人的话"}`)
	if w.Code != http.StatusForbidden {
		t.Fatalf("非作者改 status = %d, body=%s", w.Code, w.Body.String())
	}
	if judge.count("feedback") != before {
		t.Errorf("未授权更新不应调用质检：新增调用 %d 次", judge.count("feedback")-before)
	}
}
