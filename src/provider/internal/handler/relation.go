package handler

import (
	"errors"
	"net/http"
	"strings"

	"github.com/quanttide/qtcloud-operation-provider/internal/quality"
	"github.com/quanttide/qtcloud-operation-provider/internal/storage"
	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/httpx"
	corestorage "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/storage"
	quanttide_operation "github.com/quanttide/quanttide-operation-toolkit/packages/go/pkg"
)

// RelationHandler 提供反馈—用户故事关联：读公开；建需登录用户；删只限建立者本人。
//
// 没有 PUT：关联的内容就是两端引用，改哪一头都等于断一条连一条。断了不删两头，
// 原话与提炼仍在（规格 users/relation.md），所以「改」由删除再建立完成，
// 不另开一个能改写已建关联的接口。
type RelationHandler struct {
	store     *storage.RelationStore
	feedbacks *storage.FeedbackStore
	stories   *storage.StoryStore
	rules     *storage.RuleStorage
	judge     quality.Judge
	auth      *identity.Client
	authOff   bool
}

// NewRelationHandler 构造关联处理器。
func NewRelationHandler(rel *storage.RelationStore, fb *storage.FeedbackStore, st *storage.StoryStore, rules *storage.RuleStorage, judge quality.Judge, auth *identity.Client, authOff bool) *RelationHandler {
	return &RelationHandler{store: rel, feedbacks: fb, stories: st, rules: rules, judge: judge, auth: auth, authOff: authOff}
}

// Register 挂上关联路由。
func (h *RelationHandler) Register(mux *http.ServeMux) {
	mux.HandleFunc("GET /relations", h.List)
	mux.HandleFunc("GET /relations/{id}", h.Get)
	mux.HandleFunc("POST /relations", h.Create)
	mux.HandleFunc("DELETE /relations/{id}", h.Delete)
}

// List GET /relations：公开只读。
func (h *RelationHandler) List(w http.ResponseWriter, _ *http.Request) {
	items, err := h.store.List()
	if err != nil {
		writeRelationStoreError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, items)
}

// Get GET /relations/{id}：公开只读。
func (h *RelationHandler) Get(w http.ResponseWriter, r *http.Request) {
	item, err := h.store.Get(r.PathValue("id"))
	if err != nil {
		writeRelationStoreError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, item)
}

// relationPayload 是建立关联的请求体：只收两端引用，id 与审计属性由服务端生成。
type relationPayload struct {
	FeedbackID string `json:"feedback_id"`
	StoryID    string `json:"story_id"`
}

// Create POST /relations：登录用户建立关联。
//
// 两头都必须已建档：关联只负责连接，指向不存在的记录就是一条假关系。
// 同一对只连一次：重复连接没有意义，还会让计数失真。
func (h *RelationHandler) Create(w http.ResponseWriter, r *http.Request) {
	user, ok := requireUser(h.auth, h.authOff, w, r)
	if !ok {
		return
	}
	var in relationPayload
	if err := decodeJSON(r, &in); err != nil {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", "请求体不是合法 JSON")
		return
	}
	fid := strings.TrimSpace(in.FeedbackID)
	sid := strings.TrimSpace(in.StoryID)
	if fid == "" || sid == "" {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", "feedback_id 与 story_id 都必须给")
		return
	}
	fbRecord, err := h.feedbacks.Get(fid)
	if err != nil {
		writeEndError(w, err, "反馈", fid)
		return
	}
	storyRecord, err := h.stories.Get(sid)
	if err != nil {
		writeEndError(w, err, "用户故事", sid)
		return
	}
	items, err := h.store.List()
	if err != nil {
		writeRelationStoreError(w, err)
		return
	}
	for _, it := range items {
		if it.FeedbackID == fid && it.StoryID == sid {
			httpx.WriteError(w, httpx.Flat, http.StatusConflict, "duplicate_relation", "这对反馈与用户故事已经连过")
			return
		}
	}
	if !judgeRelation(w, h.judge, h.rules, r, fbRecord.Feedback, storyRecord.Story) {
		return
	}
	now := auditStamp()
	created, err := h.store.Create(&quanttide_operation.FeedbackToStory{
		FeedbackID: fid,
		StoryID:    sid,
		CreatedBy:  user.Sub,
		UpdatedBy:  user.Sub,
		CreatedAt:  now,
		UpdatedAt:  now,
	})
	if err != nil {
		writeRelationStoreError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusCreated, created)
}

// Delete DELETE /relations/{id}：登录用户断开关联，仅限建立者本人。
func (h *RelationHandler) Delete(w http.ResponseWriter, r *http.Request) {
	user, ok := requireUser(h.auth, h.authOff, w, r)
	if !ok {
		return
	}
	id := r.PathValue("id")
	item, err := h.store.Get(id)
	if err != nil {
		writeRelationStoreError(w, err)
		return
	}
	if item.CreatedBy != user.Sub {
		writeNotAuthor(w, "关联")
		return
	}
	if err := h.store.Delete(id); err != nil {
		writeRelationStoreError(w, err)
		return
	}
	httpx.WriteNoContent(w)
}

// writeEndError 把「一端不存在」映射成可读的拒绝理由，其余按 500。
func writeEndError(w http.ResponseWriter, err error, kind, id string) {
	if errors.Is(err, corestorage.ErrNotFound) {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", kind+"不存在："+id)
		return
	}
	httpx.WriteError(w, httpx.Flat, http.StatusInternalServerError, "internal_error", err.Error())
}

// writeRelationStoreError 把仓储错误映射成关联相关的对外响应。
func writeRelationStoreError(w http.ResponseWriter, err error) {
	if errors.Is(err, corestorage.ErrNotFound) {
		httpx.WriteError(w, httpx.Flat, http.StatusNotFound, "not_found", "关联不存在")
		return
	}
	httpx.WriteError(w, httpx.Flat, http.StatusInternalServerError, "internal_error", err.Error())
}
