package handler_test

import (
	"net/http"
	"strings"
	"testing"

	identity "github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
	corestorage "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/storage"

	"github.com/quanttide/qtcloud-operation-provider/internal/handler"
	"github.com/quanttide/qtcloud-operation-provider/internal/storage"
)

// newRelationServer 起一个反馈、故事、关联三套路由都在的服务（关闭账号系统，写入放行）。
func newRelationServer(t *testing.T) *http.ServeMux {
	t.Helper()
	st, err := corestorage.New(corestorage.Config{Driver: "file", Path: t.TempDir()})
	if err != nil {
		t.Fatalf("storage init: %v", err)
	}
	t.Cleanup(func() { _ = st.Close() })

	fb := storage.NewFeedbackStore(st)
	sty := storage.NewStoryStore(st)
	mux := http.NewServeMux()
	handler.NewFeedbackHandler(fb, nil, nil, nil, true).Register(mux)
	handler.NewStoryHandler(sty, nil, nil, nil, true).Register(mux)
	handler.NewRelationHandler(storage.NewRelationStore(st), fb, sty, nil, nil, nil, true).Register(mux)
	return mux
}

// 建关联要先有两头：反馈与用户故事都得已建档。
func TestRelationCreateRequiresBothEnds(t *testing.T) {
	mux := newRelationServer(t)

	f := request(t, mux, http.MethodPost, "/feedbacks", `{"content":"原话"}`)
	fid := decodeObject(t, f)["id"].(string)
	s := request(t, mux, http.MethodPost, "/stories", validStoryJSON)
	sid := decodeObject(t, s)["id"].(string)

	// 反馈存在、故事不存在：拒，并说清缺哪一头。
	w := request(t, mux, http.MethodPost, "/relations", `{"feedback_id":"`+fid+`","story_id":"0000"}`)
	if w.Code != http.StatusBadRequest {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}

	// 两头都在：建成，审计四键由服务端写。
	w = request(t, mux, http.MethodPost, "/relations", `{"feedback_id":"`+fid+`","story_id":"`+sid+`"}`)
	if w.Code != http.StatusCreated {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	got := decodeObject(t, w)
	if got["feedback_id"] != fid || got["story_id"] != sid {
		t.Errorf("两端不对: %v", got)
	}
	for _, key := range []string{"id", "created_by", "updated_by", "created_at", "updated_at"} {
		if _, ok := got[key]; !ok {
			t.Errorf("响应缺字段 %q: %s", key, w.Body.String())
		}
	}
	if s, _ := got["created_at"].(string); s == "" {
		t.Errorf("created_at 为空，应为服务端写入")
	}

	// 同一对只连一次。
	w = request(t, mux, http.MethodPost, "/relations", `{"feedback_id":"`+fid+`","story_id":"`+sid+`"}`)
	if w.Code != http.StatusConflict {
		t.Fatalf("重复连接 status = %d, body=%s", w.Code, w.Body.String())
	}
}

// 断开关联不删两头：删掉关联后反馈与故事仍可读。
func TestRelationDeleteKeepsEnds(t *testing.T) {
	mux := newRelationServer(t)

	f := request(t, mux, http.MethodPost, "/feedbacks", `{"content":"原话"}`)
	fid := decodeObject(t, f)["id"].(string)
	s := request(t, mux, http.MethodPost, "/stories", validStoryJSON)
	sid := decodeObject(t, s)["id"].(string)

	r := request(t, mux, http.MethodPost, "/relations", `{"feedback_id":"`+fid+`","story_id":"`+sid+`"}`)
	rid := decodeObject(t, r)["id"].(string)

	if w := request(t, mux, http.MethodDelete, "/relations/"+rid, ""); w.Code != http.StatusNoContent {
		t.Fatalf("删除 status = %d, body=%s", w.Code, w.Body.String())
	}
	if w := request(t, mux, http.MethodGet, "/relations/"+rid, ""); w.Code != http.StatusNotFound {
		t.Fatalf("删后仍能取到：status = %d", w.Code)
	}
	if w := request(t, mux, http.MethodGet, "/feedbacks/"+fid, ""); w.Code != http.StatusOK {
		t.Fatalf("反馈被连带删掉：status = %d", w.Code)
	}
	if w := request(t, mux, http.MethodGet, "/stories/"+sid, ""); w.Code != http.StatusOK {
		t.Fatalf("用户故事被连带删掉：status = %d", w.Code)
	}
}

// 断关联只限建立者本人；未登录不能断。
func TestRelationDeleteRequiresAuthor(t *testing.T) {
	authSrv := authServer(t, map[string]string{
		"Bearer token-u1": "u1",
		"Bearer token-u2": "u2",
	})

	st, err := corestorage.New(corestorage.Config{Driver: "file", Path: t.TempDir()})
	if err != nil {
		t.Fatalf("storage init: %v", err)
	}
	t.Cleanup(func() { _ = st.Close() })

	fb := storage.NewFeedbackStore(st)
	sty := storage.NewStoryStore(st)
	client := identity.New(authSrv.URL)
	mux := http.NewServeMux()
	handler.NewFeedbackHandler(fb, nil, nil, client, false).Register(mux)
	handler.NewStoryHandler(sty, nil, nil, client, false).Register(mux)
	handler.NewRelationHandler(storage.NewRelationStore(st), fb, sty, nil, nil, client, false).Register(mux)

	f := doAuth(mux, http.MethodPost, "/feedbacks", "Bearer token-u1", `{"content":"原话"}`)
	fid, _ := decodeObject(t, f)["id"].(string)
	s := doAuth(mux, http.MethodPost, "/stories", "Bearer token-u1", validStoryJSON)
	sid, _ := decodeObject(t, s)["id"].(string)

	r := doAuth(mux, http.MethodPost, "/relations", "Bearer token-u1", `{"feedback_id":"`+fid+`","story_id":"`+sid+`"}`)
	if r.Code != http.StatusCreated {
		t.Fatalf("status = %d, body=%s", r.Code, r.Body.String())
	}
	rid, _ := decodeObject(t, r)["id"].(string)
	if got := decodeObject(t, r)["created_by"]; got != "u1" {
		t.Errorf("created_by = %v，期望 u1", got)
	}

	// 未登录不能断。
	if w := doAuth(mux, http.MethodDelete, "/relations/"+rid, "", ""); w.Code != http.StatusUnauthorized {
		t.Fatalf("无凭据 status = %d, body=%s", w.Code, w.Body.String())
	}

	// 别人断不了。
	w := doAuth(mux, http.MethodDelete, "/relations/"+rid, "Bearer token-u2", "")
	if w.Code != http.StatusForbidden {
		t.Fatalf("非建立者 status = %d, body=%s", w.Code, w.Body.String())
	}
	if got := w.Body.String(); got == "" || !strings.Contains(got, "not_author") {
		t.Errorf("错误码不是 not_author：%s", got)
	}

	// 本人可以。
	if w = doAuth(mux, http.MethodDelete, "/relations/"+rid, "Bearer token-u1", ""); w.Code != http.StatusNoContent {
		t.Fatalf("建立者 status = %d, body=%s", w.Code, w.Body.String())
	}
}
