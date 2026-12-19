package handler

import (
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/quanttide/qtcloud-operation-provider/internal/domain"
	"github.com/quanttide/qtcloud-operation-provider/internal/store"
	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/httpx"
	corestorage "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/storage"
)

// FeedbackHandler 提供反馈的 CRUD：读公开；写需管理员（或本地联调关闭账号系统时放行）。
type FeedbackHandler struct {
	store   *store.FeedbackStore
	auth    *identity.Client
	authOff bool
}

// NewFeedbackHandler 构造反馈处理器。
func NewFeedbackHandler(s *store.FeedbackStore, auth *identity.Client, authOff bool) *FeedbackHandler {
	return &FeedbackHandler{store: s, auth: auth, authOff: authOff}
}

// Register 挂上反馈路由。
func (h *FeedbackHandler) Register(mux *http.ServeMux) {
	mux.HandleFunc("GET /feedbacks", h.List)
	mux.HandleFunc("GET /feedbacks/{id}", h.Get)
	mux.HandleFunc("POST /feedbacks", h.Create)
	mux.HandleFunc("PUT /feedbacks/{id}", h.Update)
	mux.HandleFunc("DELETE /feedbacks/{id}", h.Delete)
}

// List GET /feedbacks：公开只读，按更新时间倒序。
func (h *FeedbackHandler) List(w http.ResponseWriter, _ *http.Request) {
	items, err := h.store.List()
	if err != nil {
		writeStoreError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, items)
}

// Get GET /feedbacks/{id}：公开只读。
func (h *FeedbackHandler) Get(w http.ResponseWriter, r *http.Request) {
	item, err := h.store.Get(r.PathValue("id"))
	if err != nil {
		writeStoreError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, item)
}

// createPayload 是新建反馈的请求体（审计字段由服务端写回）。
type createPayload struct {
	Title       string `json:"title"`
	Description string `json:"description"`
	Content     string `json:"content"`
}

// Create POST /feedbacks：管理员新建。
func (h *FeedbackHandler) Create(w http.ResponseWriter, r *http.Request) {
	subject, ok := h.requireWrite(w, r)
	if !ok {
		return
	}
	var in createPayload
	if err := decodeJSON(r, &in); err != nil {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", "请求体不是合法 JSON")
		return
	}
	if msg := validateFeedback(in.Title, in.Description); msg != "" {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", msg)
		return
	}
	now := nowRFC3339()
	in.Title = strings.TrimSpace(in.Title)
	created, err := h.store.Create(&domain.Feedback{
		Title:       in.Title,
		Description: in.Description,
		Content:     in.Content,
		CreatedAt:   now,
		UpdatedAt:   now,
		CreatedBy:   subject,
		UpdatedBy:   subject,
	})
	if err != nil {
		writeStoreError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusCreated, created)
}

// updatePayload 是局部更新补丁：只改出现的字段。
type updatePayload struct {
	Title       *string `json:"title"`
	Description *string `json:"description"`
	Content     *string `json:"content"`
}

// Update PUT /feedbacks/{id}：管理员局部更新。
func (h *FeedbackHandler) Update(w http.ResponseWriter, r *http.Request) {
	subject, ok := h.requireWrite(w, r)
	if !ok {
		return
	}
	id := r.PathValue("id")
	item, err := h.store.Get(id)
	if err != nil {
		writeStoreError(w, err)
		return
	}
	var in updatePayload
	if err := decodeJSON(r, &in); err != nil {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", "请求体不是合法 JSON")
		return
	}
	if in.Title != nil {
		item.Title = *in.Title
	}
	if in.Description != nil {
		item.Description = *in.Description
	}
	if in.Content != nil {
		item.Content = *in.Content
	}
	if msg := validateFeedback(item.Title, item.Description); msg != "" {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", msg)
		return
	}
	item.Title = strings.TrimSpace(item.Title)
	item.UpdatedAt = nowRFC3339()
	item.UpdatedBy = subject
	updated, err := h.store.Update(id, item)
	if err != nil {
		writeStoreError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, updated)
}

// Delete DELETE /feedbacks/{id}：管理员删除。
func (h *FeedbackHandler) Delete(w http.ResponseWriter, r *http.Request) {
	if _, ok := h.requireWrite(w, r); !ok {
		return
	}
	if err := h.store.Delete(r.PathValue("id")); err != nil {
		writeStoreError(w, err)
		return
	}
	httpx.WriteNoContent(w)
}

// requireWrite 校验写入权限并返回审计主体。
//
// 账号系统关闭（本地联调）时取 X-User 头，缺省 anonymous；
// 否则经 qtcloud-auth /userinfo 核对，role=admin 才放行。
func (h *FeedbackHandler) requireWrite(w http.ResponseWriter, r *http.Request) (string, bool) {
	if h.authOff {
		subject := strings.TrimSpace(r.Header.Get("X-User"))
		if subject == "" {
			subject = "anonymous"
		}
		return subject, true
	}
	if h.auth == nil {
		httpx.WriteError(w, httpx.Flat, http.StatusServiceUnavailable, "auth_unavailable", "身份服务未配置")
		return "", false
	}
	user, err := h.auth.UserInfo(r.Context(), r.Header.Get("Authorization"))
	if err != nil {
		writeAuthError(w, err)
		return "", false
	}
	if user.Role != "admin" {
		httpx.WriteError(w, httpx.Flat, http.StatusForbidden, "admin_required", "需要管理员权限")
		return "", false
	}
	subject := user.Sub
	if subject == "" {
		subject = user.Username
	}
	return subject, true
}

// validateFeedback 校验必填字段，返回空串表示通过。
func validateFeedback(title, description string) string {
	if strings.TrimSpace(title) == "" {
		return "title 不能为空"
	}
	if strings.TrimSpace(description) == "" {
		return "description 不能为空"
	}
	return ""
}

// writeStoreError 把仓储错误映射成对外响应。
func writeStoreError(w http.ResponseWriter, err error) {
	if errors.Is(err, corestorage.ErrNotFound) {
		httpx.WriteError(w, httpx.Flat, http.StatusNotFound, "not_found", "反馈不存在")
		return
	}
	httpx.WriteError(w, httpx.Flat, http.StatusInternalServerError, "internal_error", err.Error())
}

// nowRFC3339 返回当前 UTC 时间（RFC 3339）。
func nowRFC3339() string { return time.Now().UTC().Format(time.RFC3339) }
