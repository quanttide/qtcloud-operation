package handler_test

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
	corestorage "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/storage"

	"github.com/quanttide/qtcloud-operation-provider/internal/handler"
	"github.com/quanttide/qtcloud-operation-provider/internal/storage"
)

// newTestServer 起一个落在临时目录、关闭账号系统（写入放行）的反馈服务。
func newTestServer(t *testing.T) (*http.ServeMux, corestorage.Storage) {
	t.Helper()
	st, err := corestorage.New(corestorage.Config{Driver: "file", Path: t.TempDir()})
	if err != nil {
		t.Fatalf("storage init: %v", err)
	}
	t.Cleanup(func() { _ = st.Close() })

	h := handler.NewFeedbackHandler(storage.NewFeedbackStore(st), nil, true)
	mux := http.NewServeMux()
	h.Register(mux)
	return mux, st
}

func request(t *testing.T, mux *http.ServeMux, method, path, body string) *httptest.ResponseRecorder {
	t.Helper()
	var r *http.Request
	if body == "" {
		r = httptest.NewRequest(method, path, nil)
	} else {
		r = httptest.NewRequest(method, path, strings.NewReader(body))
	}
	w := httptest.NewRecorder()
	mux.ServeHTTP(w, r)
	return w
}

func decodeObject(t *testing.T, w *httptest.ResponseRecorder) map[string]any {
	t.Helper()
	var m map[string]any
	if err := json.Unmarshal(w.Body.Bytes(), &m); err != nil {
		t.Fatalf("decode body: %v (body=%s)", err, w.Body.String())
	}
	return m
}

// 新建写入四个审计键；账号系统关闭时表示人的键为空，不伪造。
func TestCreateWritesAuditFields(t *testing.T) {
	mux, _ := newTestServer(t)

	w := request(t, mux, http.MethodPost, "/feedbacks", `{"content":"原话"}`)
	if w.Code != http.StatusCreated {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	got := decodeObject(t, w)

	for _, key := range []string{"id", "content", "created_by", "updated_by", "created_at", "updated_at"} {
		if _, ok := got[key]; !ok {
			t.Errorf("响应缺字段 %q: %s", key, w.Body.String())
		}
	}
	if got["content"] != "原话" {
		t.Errorf("content = %v", got["content"])
	}
	for _, key := range []string{"created_at", "updated_at"} {
		if s, _ := got[key].(string); s == "" {
			t.Errorf("%s 为空，应为服务端写入的时间", key)
		}
	}
}

// 存量记录只有 id/content，读取不能报错。
func TestGetLegacyRecord(t *testing.T) {
	mux, st := newTestServer(t)

	raw := []byte(`{"id":"legacy","content":"旧话"}`)
	if err := st.Put("feedbacks", "legacy", raw); err != nil {
		t.Fatalf("seed: %v", err)
	}

	w := request(t, mux, http.MethodGet, "/feedbacks/legacy", "")
	if w.Code != http.StatusOK {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	got := decodeObject(t, w)
	if got["content"] != "旧话" {
		t.Errorf("content = %v", got["content"])
	}
}

// 更新只刷更新面，建档面保持原值；存量记录缺建档时间也不补。
func TestUpdateKeepsCreatedAudit(t *testing.T) {
	mux, st := newTestServer(t)

	raw := []byte(`{"id":"legacy","content":"旧话"}`)
	if err := st.Put("feedbacks", "legacy", raw); err != nil {
		t.Fatalf("seed: %v", err)
	}

	w := request(t, mux, http.MethodPut, "/feedbacks/legacy", `{"content":"改过"}`)
	if w.Code != http.StatusOK {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	got := decodeObject(t, w)
	if got["content"] != "改过" {
		t.Errorf("content = %v", got["content"])
	}
	if s, _ := got["updated_at"].(string); s == "" {
		t.Error("updated_at 为空，应为服务端写入的时间")
	}
	if got["created_at"] != "" {
		t.Errorf("存量记录 created_at 应保持空，得到 %v", got["created_at"])
	}

	// 新建的记录更新后创建时间不变。
	created := decodeObject(t, request(t, mux, http.MethodPost, "/feedbacks", `{"content":"新话"}`))
	id, _ := created["id"].(string)
	createdAt, _ := created["created_at"].(string)

	w = request(t, mux, http.MethodPut, "/feedbacks/"+id, `{"content":"新话改"}`)
	if w.Code != http.StatusOK {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	updated := decodeObject(t, w)
	if updated["created_at"] != createdAt {
		t.Errorf("created_at 被改写：%v -> %v", createdAt, updated["created_at"])
	}
}

// 列表把记录汇成 JSON 数组。
func TestListReturnsArray(t *testing.T) {
	mux, _ := newTestServer(t)

	if w := request(t, mux, http.MethodGet, "/feedbacks", ""); w.Code != http.StatusOK || strings.TrimSpace(w.Body.String()) != "[]" {
		t.Fatalf("空集合: status=%d body=%s", w.Code, w.Body.String())
	}

	request(t, mux, http.MethodPost, "/feedbacks", `{"content":"一条"}`)

	w := request(t, mux, http.MethodGet, "/feedbacks", "")
	if w.Code != http.StatusOK {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	var arr []map[string]any
	if err := json.Unmarshal(w.Body.Bytes(), &arr); err != nil {
		t.Fatalf("decode: %v", err)
	}
	if len(arr) != 1 || arr[0]["content"] != "一条" {
		t.Fatalf("list = %v", arr)
	}
}

// 登录用户即可写：角色为空也能新建，建档人取 /userinfo 的 sub；无凭据不放行。
func TestAuthenticatedUserCanWrite(t *testing.T) {
	authSrv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/userinfo" {
			http.NotFound(w, r)
			return
		}
		if r.Header.Get("Authorization") != "Bearer token-u1" {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusUnauthorized)
			_, _ = w.Write([]byte(`{"error":"invalid_token"}`))
			return
		}
		_, _ = w.Write([]byte(`{"sub":"u1","username":"founder","role":""}`))
	}))
	defer authSrv.Close()

	st, err := corestorage.New(corestorage.Config{Driver: "file", Path: t.TempDir()})
	if err != nil {
		t.Fatalf("storage init: %v", err)
	}
	t.Cleanup(func() { _ = st.Close() })

	h := handler.NewFeedbackHandler(storage.NewFeedbackStore(st), identity.New(authSrv.URL), false)
	mux := http.NewServeMux()
	h.Register(mux)

	// 没有凭据：不放行，并给出 Bearer 挑战头。
	r := httptest.NewRequest(http.MethodPost, "/feedbacks", strings.NewReader(`{"content":"原话"}`))
	w := httptest.NewRecorder()
	mux.ServeHTTP(w, r)
	if w.Code != http.StatusUnauthorized {
		t.Fatalf("无凭据 status = %d, body=%s", w.Code, w.Body.String())
	}
	if w.Header().Get("WWW-Authenticate") == "" {
		t.Error("401 缺 WWW-Authenticate 挑战头")
	}

	// 有效凭据、角色为空：可以写，建档人与更新人记 sub。
	r = httptest.NewRequest(http.MethodPost, "/feedbacks", strings.NewReader(`{"content":"原话"}`))
	r.Header.Set("Authorization", "Bearer token-u1")
	w = httptest.NewRecorder()
	mux.ServeHTTP(w, r)
	if w.Code != http.StatusCreated {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	got := decodeObject(t, w)
	if got["created_by"] != "u1" {
		t.Errorf("created_by = %v，期望 u1", got["created_by"])
	}
	if got["updated_by"] != "u1" {
		t.Errorf("updated_by = %v，期望 u1", got["updated_by"])
	}
}
