package handler

import (
	"errors"
	"net/http"

	"github.com/quanttide/qtcloud-operation-provider/internal/quality"
	"github.com/quanttide/qtcloud-operation-provider/internal/storage"
	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/httpx"
	corestorage "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/storage"
)

// StoryHandler 提供用户故事的 CRUD：读公开；写需登录用户；改、删只限提交者本人。
//
// 实体复用标准库的 quanttide_operation.Story，平台记录额外带 business / product 标记。
// 请求体是一整条故事 JSON（name / label / story / criteria，可带 business / product），
// id 与审计属性由服务端生成。
type StoryHandler struct {
	store   *storage.StoryStore
	rules   *storage.RuleStorage
	judge   quality.Judge
	auth    *identity.Client
	authOff bool
}

// NewStoryHandler 构造用户故事处理器。
func NewStoryHandler(s *storage.StoryStore, rules *storage.RuleStorage, judge quality.Judge, auth *identity.Client, authOff bool) *StoryHandler {
	return &StoryHandler{store: s, rules: rules, judge: judge, auth: auth, authOff: authOff}
}

// Register 挂上用户故事路由。
func (h *StoryHandler) Register(mux *http.ServeMux) {
	mux.HandleFunc("GET /stories", h.List)
	mux.HandleFunc("GET /stories/{id}", h.Get)
	mux.HandleFunc("POST /stories", h.Create)
	mux.HandleFunc("PUT /stories/{id}", h.Update)
	mux.HandleFunc("DELETE /stories/{id}", h.Delete)
}

// List GET /stories：公开只读。
func (h *StoryHandler) List(w http.ResponseWriter, _ *http.Request) {
	items, err := h.store.List()
	if err != nil {
		writeStoryStoreError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, items)
}

// Get GET /stories/{id}：公开只读。
func (h *StoryHandler) Get(w http.ResponseWriter, r *http.Request) {
	item, err := h.store.Get(r.PathValue("id"))
	if err != nil {
		writeStoryStoreError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, item)
}

// Create POST /stories：登录用户新建。
//
// 请求体是一整条故事 JSON，可带 id 与审计键；服务端忽略它们，重新生成 id 并写入审计。
func (h *StoryHandler) Create(w http.ResponseWriter, r *http.Request) {
	user, ok := requireUser(h.auth, h.authOff, w, r)
	if !ok {
		return
	}
	var in storage.StoryRecord
	if err := decodeJSON(r, &in); err != nil {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", "请求体不是合法 JSON")
		return
	}
	in.ID = "" // 由仓储生成
	if err := in.Validate(); err != nil {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", err.Error())
		return
	}
	if !judgeStory(w, h.judge, h.rules, r, in.Story) {
		return
	}
	now := auditStamp()
	in.CreatedBy = user.Sub
	in.UpdatedBy = user.Sub
	in.CreatedAt = now
	in.UpdatedAt = now
	created, err := h.store.Create(&in)
	if err != nil {
		writeStoryStoreError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusCreated, created)
}

// Update PUT /stories/{id}：登录用户更新内容三键与验收，仅限提交者本人。
//
// 请求体同样是整条故事 JSON；id 与建档面保留，替换 name / label / story / criteria，
// business / product 也按请求体刷新。
func (h *StoryHandler) Update(w http.ResponseWriter, r *http.Request) {
	user, ok := requireUser(h.auth, h.authOff, w, r)
	if !ok {
		return
	}
	id := r.PathValue("id")
	item, err := h.store.Get(id)
	if err != nil {
		writeStoryStoreError(w, err)
		return
	}
	var in storage.StoryRecord
	if err := decodeJSON(r, &in); err != nil {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", "请求体不是合法 JSON")
		return
	}
	if !ownsStory(item, user) {
		writeNotAuthor(w, "用户故事")
		return
	}
	// StoryRecord 内嵌标准库 Story，而 Story 里又有一个同名 story 段：
	// `item.Story = in.Story` 换掉的是整个内嵌结构，会连 id 与四个审计键一起抹掉。
	// 所以只逐段替换内容面，id 与 created_* 保留原值。
	item.Name = in.Name
	item.Label = in.Label
	item.Story.Story = in.Story.Story
	item.Criteria = in.Criteria
	item.Business = in.Business
	item.Product = in.Product
	if err := item.Validate(); err != nil {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", err.Error())
		return
	}
	if !judgeStory(w, h.judge, h.rules, r, item.Story) {
		return
	}
	// created_* 保留原值；只刷更新面。
	item.UpdatedBy = user.Sub
	item.UpdatedAt = auditStamp()
	updated, err := h.store.Update(id, item)
	if err != nil {
		writeStoryStoreError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, updated)
}

// Delete DELETE /stories/{id}：登录用户删除，仅限提交者本人。
func (h *StoryHandler) Delete(w http.ResponseWriter, r *http.Request) {
	user, ok := requireUser(h.auth, h.authOff, w, r)
	if !ok {
		return
	}
	id := r.PathValue("id")
	item, err := h.store.Get(id)
	if err != nil {
		writeStoryStoreError(w, err)
		return
	}
	if !ownsStory(item, user) {
		writeNotAuthor(w, "用户故事")
		return
	}
	if err := h.store.Delete(id); err != nil {
		writeStoryStoreError(w, err)
		return
	}
	httpx.WriteNoContent(w)
}

// ownsStory 判定当前用户是否是这条用户故事的提交者。
func ownsStory(item *storage.StoryRecord, user identity.User) bool {
	return item.CreatedBy == user.Sub
}

// writeStoryStoreError 把仓储错误映射成用户故事相关的对外响应。
func writeStoryStoreError(w http.ResponseWriter, err error) {
	if errors.Is(err, corestorage.ErrNotFound) {
		httpx.WriteError(w, httpx.Flat, http.StatusNotFound, "not_found", "用户故事不存在")
		return
	}
	httpx.WriteError(w, httpx.Flat, http.StatusInternalServerError, "internal_error", err.Error())
}
