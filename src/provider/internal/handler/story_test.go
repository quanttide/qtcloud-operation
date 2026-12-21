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

// validStoryJSON 是一条满足规格的故事：三段齐全、至少一条可判验收。
const validStoryJSON = `{
  "name": "new-course-diagnosis",
  "label": "新课衔接诊断",
  "story": {
    "who": "课程负责人",
    "what": "在衔接关系未定时诊断新课的衔接断层",
    "why": "不必先想清衔接蓝图就能判断新课该补什么"
  },
  "criteria": [
    {"given": "课程云里已有两门课", "then": "报出至少一处衔接断层"}
  ]
}`

func newStoryServer(t *testing.T) (*http.ServeMux, corestorage.Storage) {
	t.Helper()
	st, err := corestorage.New(corestorage.Config{Driver: "file", Path: t.TempDir()})
	if err != nil {
		t.Fatalf("storage init: %v", err)
	}
	t.Cleanup(func() { _ = st.Close() })

	h := handler.NewStoryHandler(storage.NewStoryStore(st), nil, nil, nil, true)
	mux := http.NewServeMux()
	h.Register(mux)
	return mux, st
}

// 新建：id 由服务端生成，内容三键与验收原样落盘，审计时间由服务端写入。
func TestStoryCreateGeneratesIDAndAudit(t *testing.T) {
	mux, _ := newStoryServer(t)

	w := request(t, mux, http.MethodPost, "/stories", validStoryJSON)
	if w.Code != http.StatusCreated {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	got := decodeObject(t, w)
	if s, _ := got["id"].(string); s == "" {
		t.Fatalf("id 为空，应由服务端生成：%s", w.Body.String())
	}
	if got["name"] != "new-course-diagnosis" || got["label"] != "新课衔接诊断" {
		t.Errorf("name/label 未保留：%v", got)
	}
	if s, _ := got["created_at"].(string); s == "" {
		t.Error("created_at 为空，应为服务端写入的时间")
	}
}

// 三段缺一不算故事：缺 why 时拒绝。
func TestStoryCreateRejectsIncomplete(t *testing.T) {
	mux, _ := newStoryServer(t)

	body := strings.Replace(validStoryJSON, `"why": "不必先想清衔接蓝图就能判断新课该补什么"`, `"why": ""`, 1)
	w := request(t, mux, http.MethodPost, "/stories", body)
	if w.Code != http.StatusBadRequest {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	if !strings.Contains(w.Body.String(), "invalid_request") {
		t.Errorf("错误码不是 invalid_request：%s", w.Body.String())
	}
}

// 列表把记录汇成 JSON 数组。
func TestStoryListReturnsArray(t *testing.T) {
	mux, _ := newStoryServer(t)

	if w := request(t, mux, http.MethodGet, "/stories", ""); w.Code != http.StatusOK || strings.TrimSpace(w.Body.String()) != "[]" {
		t.Fatalf("空集合: status=%d body=%s", w.Code, w.Body.String())
	}

	request(t, mux, http.MethodPost, "/stories", validStoryJSON)

	w := request(t, mux, http.MethodGet, "/stories", "")
	var arr []map[string]any
	if err := json.Unmarshal(w.Body.Bytes(), &arr); err != nil {
		t.Fatalf("decode: %v", err)
	}
	if len(arr) != 1 || arr[0]["name"] != "new-course-diagnosis" {
		t.Fatalf("list = %v", arr)
	}
}

// 改、删只限提交者本人：和反馈同一条规矩。
func TestStoryUpdateDeleteRequiresAuthor(t *testing.T) {
	authSrv := authServer(t, map[string]string{
		"Bearer token-u1": "u1",
		"Bearer token-u2": "u2",
	})

	st, err := corestorage.New(corestorage.Config{Driver: "file", Path: t.TempDir()})
	if err != nil {
		t.Fatalf("storage init: %v", err)
	}
	t.Cleanup(func() { _ = st.Close() })

	h := handler.NewStoryHandler(storage.NewStoryStore(st), nil, nil, identity.New(authSrv.URL), false)
	mux := http.NewServeMux()
	h.Register(mux)

	created := doAuth(mux, http.MethodPost, "/stories", "Bearer token-u1", validStoryJSON)
	if created.Code != http.StatusCreated {
		t.Fatalf("status = %d, body=%s", created.Code, created.Body.String())
	}
	id, _ := decodeObject(t, created)["id"].(string)
	if got := decodeObject(t, created)["created_by"]; got != "u1" {
		t.Errorf("created_by = %v，期望 u1", got)
	}

	// 别人改不了。
	w := doAuth(mux, http.MethodPut, "/stories/"+id, "Bearer token-u2", validStoryJSON)
	if w.Code != http.StatusForbidden || !strings.Contains(w.Body.String(), "not_author") {
		t.Fatalf("非作者改 status = %d, body=%s", w.Code, w.Body.String())
	}

	// 别人也删不了。
	if w = doAuth(mux, http.MethodDelete, "/stories/"+id, "Bearer token-u2", ""); w.Code != http.StatusForbidden {
		t.Fatalf("非作者删 status = %d, body=%s", w.Code, w.Body.String())
	}

	// 本人可以；改只刷更新面，建档人与建档时间不被抹掉。
	put := doAuth(mux, http.MethodPut, "/stories/"+id, "Bearer token-u1", validStoryJSON)
	if put.Code != http.StatusOK {
		t.Fatalf("作者改 status = %d, body=%s", put.Code, put.Body.String())
	}
	createdAt := decodeObject(t, created)["created_at"]
	updated := decodeObject(t, put)
	if updated["created_by"] != "u1" || updated["created_at"] != createdAt {
		t.Errorf("改后被抹了建档面：created_by=%v created_at=%v（原 %v）", updated["created_by"], updated["created_at"], createdAt)
	}
	if w = doAuth(mux, http.MethodDelete, "/stories/"+id, "Bearer token-u1", ""); w.Code != http.StatusNoContent {
		t.Fatalf("作者删 status = %d, body=%s", w.Code, w.Body.String())
	}
}
