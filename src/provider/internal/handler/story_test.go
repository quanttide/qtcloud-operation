package handler_test

import (
	"encoding/json"
	"net/http"
	"strings"
	"testing"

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

	h := handler.NewStoryHandler(storage.NewStoryStore(st), nil, true)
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
