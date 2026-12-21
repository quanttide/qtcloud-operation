package handler_test

import (
	"encoding/json"
	"net/http"
	"strings"
	"testing"

	identity "github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
	corestorage "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/storage"

	"github.com/quanttide/qtcloud-operation-provider/internal/handler"
	"github.com/quanttide/qtcloud-operation-provider/internal/storage"
)

// newRuleServer 起一个只挂质检规则路由的服务（关闭账号系统，写入放行）。
func newRuleServer(t *testing.T) (*http.ServeMux, *storage.RuleStorage) {
	t.Helper()
	st, err := corestorage.New(corestorage.Config{Driver: "file", Path: t.TempDir()})
	if err != nil {
		t.Fatalf("storage init: %v", err)
	}
	t.Cleanup(func() { _ = st.Close() })

	rs := storage.NewRuleStorage(st)
	mux := http.NewServeMux()
	handler.NewRuleHandler(rs, nil, true).Register(mux)
	return mux, rs
}

func TestRuleCRUDAndTargetFilter(t *testing.T) {
	mux, _ := newRuleServer(t)

	w := request(t, mux, http.MethodPost, "/rules", `{"target":"feedback","key":"feedback.custom","title":"自定义规则","question":"是自定义规则吗？","severity":"hard"}`)
	if w.Code != http.StatusCreated {
		t.Fatalf("建规则 status = %d, body=%s", w.Code, w.Body.String())
	}
	created := decodeObject(t, w)
	id, _ := created["id"].(string)
	if id == "" {
		t.Fatalf("id 为空：%s", w.Body.String())
	}
	if created["target"] != "feedback" || created["key"] != "feedback.custom" || created["severity"] != "hard" {
		t.Errorf("字段不对：%v", created)
	}
	for _, key := range []string{"created_by", "updated_by", "created_at", "updated_at"} {
		if _, ok := created[key]; !ok {
			t.Errorf("响应缺审计键 %q：%s", key, w.Body.String())
		}
	}
	createdAt, _ := created["created_at"].(string)

	// 再建一条故事规则。
	w = request(t, mux, http.MethodPost, "/rules", `{"target":"story","key":"story.custom","title":"故事规则","question":"是故事规则吗？","severity":"soft"}`)
	if w.Code != http.StatusCreated {
		t.Fatalf("建故事规则 status = %d, body=%s", w.Code, w.Body.String())
	}

	// 列表与 target 过滤。
	w = request(t, mux, http.MethodGet, "/rules", "")
	var all []map[string]any
	if err := json.Unmarshal(w.Body.Bytes(), &all); err != nil || len(all) != 2 {
		t.Fatalf("全部规则列表不对：status=%d body=%s err=%v", w.Code, w.Body.String(), err)
	}
	w = request(t, mux, http.MethodGet, "/rules?target=feedback", "")
	var onlyFeedback []map[string]any
	if err := json.Unmarshal(w.Body.Bytes(), &onlyFeedback); err != nil || len(onlyFeedback) != 1 || onlyFeedback[0]["key"] != "feedback.custom" {
		t.Fatalf("feedback 过滤不对：status=%d body=%s err=%v", w.Code, w.Body.String(), err)
	}
	w = request(t, mux, http.MethodGet, "/rules?target=relation", "")
	if w.Code != http.StatusOK || strings.TrimSpace(w.Body.String()) != "[]" {
		t.Fatalf("relation 过滤应为空数组：status=%d body=%s", w.Code, w.Body.String())
	}
	w = request(t, mux, http.MethodGet, "/rules?target=bogus", "")
	if w.Code != http.StatusBadRequest || !strings.Contains(w.Body.String(), "invalid_request") {
		t.Fatalf("非法 target 过滤应 400：status=%d body=%s", w.Code, w.Body.String())
	}

	// 详情。
	w = request(t, mux, http.MethodGet, "/rules/"+id, "")
	if w.Code != http.StatusOK {
		t.Fatalf("详情 status = %d, body=%s", w.Code, w.Body.String())
	}
	if got := decodeObject(t, w); got["question"] != "是自定义规则吗？" {
		t.Errorf("详情不对：%v", got)
	}

	// 更新：替换可编辑字段，建档时间保留。
	w = request(t, mux, http.MethodPut, "/rules/"+id, `{"target":"feedback","key":"feedback.custom","title":"改过的规则","question":"改过的问题吗？","severity":"soft"}`)
	if w.Code != http.StatusOK {
		t.Fatalf("更新 status = %d, body=%s", w.Code, w.Body.String())
	}
	updated := decodeObject(t, w)
	if updated["title"] != "改过的规则" || updated["question"] != "改过的问题吗？" || updated["severity"] != "soft" {
		t.Errorf("更新未生效：%v", updated)
	}
	if updated["id"] != id || updated["created_at"] != createdAt {
		t.Errorf("更新改动了 id 或建档时间：%v（原 created_at=%v）", updated, createdAt)
	}
	for _, key := range []string{"updated_by", "updated_at"} {
		if _, ok := updated[key]; !ok {
			t.Errorf("更新响应缺 %q", key)
		}
	}

	// 删除。
	w = request(t, mux, http.MethodDelete, "/rules/"+id, "")
	if w.Code != http.StatusNoContent {
		t.Fatalf("删除 status = %d, body=%s", w.Code, w.Body.String())
	}
	if w = request(t, mux, http.MethodGet, "/rules/"+id, ""); w.Code != http.StatusNotFound {
		t.Fatalf("删后仍能取到：status = %d", w.Code)
	}
}

func TestRuleValidationAndDuplicateKey(t *testing.T) {
	mux, _ := newRuleServer(t)

	cases := []struct {
		name string
		body string
	}{
		{"缺 target", `{"key":"a","title":"t","question":"q"}`},
		{"非法 target", `{"target":"users","key":"a","title":"t","question":"q"}`},
		{"空 key", `{"target":"feedback","key":" ","title":"t","question":"q"}`},
		{"空 title", `{"target":"feedback","key":"a","title":" ","question":"q"}`},
		{"空 question", `{"target":"feedback","key":"a","title":"t","question":" "}`},
		{"非法 severity", `{"target":"feedback","key":"a","title":"t","question":"q","severity":"fatal"}`},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			w := request(t, mux, http.MethodPost, "/rules", tc.body)
			if w.Code != http.StatusBadRequest || !strings.Contains(w.Body.String(), "invalid_request") {
				t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
			}
		})
	}

	// severity 留空默认 hard。
	w := request(t, mux, http.MethodPost, "/rules", `{"target":"feedback","key":"feedback.auto","title":"自动","question":"行吗？"}`)
	if w.Code != http.StatusCreated {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	if got := decodeObject(t, w); got["severity"] != "hard" {
		t.Errorf("severity 默认应为 hard：%v", got["severity"])
	}
	firstID, _ := decodeObject(t, w)["id"].(string)

	// 重复 key 拒绝。
	w = request(t, mux, http.MethodPost, "/rules", `{"target":"story","key":"feedback.auto","title":"重复","question":"行吗？","severity":"hard"}`)
	if w.Code != http.StatusConflict || !strings.Contains(w.Body.String(), "duplicate_rule") {
		t.Fatalf("重复 key 应 409 duplicate_rule：status=%d body=%s", w.Code, w.Body.String())
	}

	// 更新成别人的 key 也拒绝。
	w = request(t, mux, http.MethodPost, "/rules", `{"target":"feedback","key":"feedback.other","title":"另一条","question":"行吗？","severity":"hard"}`)
	if w.Code != http.StatusCreated {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	w = request(t, mux, http.MethodPut, "/rules/"+firstID, `{"target":"feedback","key":"feedback.other","title":"t","question":"q","severity":"hard"}`)
	if w.Code != http.StatusConflict || !strings.Contains(w.Body.String(), "duplicate_rule") {
		t.Fatalf("更新为重复 key 应 409：status=%d body=%s", w.Code, w.Body.String())
	}
}

func TestRuleWritesRequireLoginAndAreShared(t *testing.T) {
	authSrv := authServer(t, map[string]string{
		"Bearer token-u1": "u1",
		"Bearer token-u2": "u2",
	})
	st, err := corestorage.New(corestorage.Config{Driver: "file", Path: t.TempDir()})
	if err != nil {
		t.Fatalf("storage init: %v", err)
	}
	t.Cleanup(func() { _ = st.Close() })

	rs := storage.NewRuleStorage(st)
	mux := http.NewServeMux()
	handler.NewRuleHandler(rs, identity.New(authSrv.URL), false).Register(mux)

	// 读公开。
	if w := doAuth(mux, http.MethodGet, "/rules", "", ""); w.Code != http.StatusOK {
		t.Fatalf("公开读 status = %d, body=%s", w.Code, w.Body.String())
	}
	// 未登录不能写。
	if w := doAuth(mux, http.MethodPost, "/rules", "", `{"target":"feedback","key":"rule.a","title":"t","question":"q"}`); w.Code != http.StatusUnauthorized {
		t.Fatalf("未登录新建 status = %d, body=%s", w.Code, w.Body.String())
	}

	created := doAuth(mux, http.MethodPost, "/rules", "Bearer token-u1", `{"target":"feedback","key":"rule.a","title":"t","question":"q","severity":"hard"}`)
	if created.Code != http.StatusCreated {
		t.Fatalf("u1 新建 status = %d, body=%s", created.Code, created.Body.String())
	}
	id, _ := decodeObject(t, created)["id"].(string)
	if got := decodeObject(t, created)["created_by"]; got != "u1" {
		t.Errorf("created_by = %v，期望 u1", got)
	}

	// 规则是共享标准：别的登录用户也能改、删。
	put := doAuth(mux, http.MethodPut, "/rules/"+id, "Bearer token-u2", `{"target":"feedback","key":"rule.a","title":"改过","question":"q","severity":"hard"}`)
	if put.Code != http.StatusOK {
		t.Fatalf("u2 修改 status = %d, body=%s", put.Code, put.Body.String())
	}
	if got := decodeObject(t, put)["updated_by"]; got != "u2" {
		t.Errorf("updated_by = %v，期望 u2", got)
	}
	if w := doAuth(mux, http.MethodDelete, "/rules/"+id, "Bearer token-u2", ""); w.Code != http.StatusNoContent {
		t.Fatalf("u2 删除 status = %d, body=%s", w.Code, w.Body.String())
	}
}
