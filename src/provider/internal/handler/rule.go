package handler

import (
	"errors"
	"net/http"
	"strings"

	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/httpx"
	corestorage "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/storage"

	"github.com/quanttide/qtcloud-operation-provider/internal/quality"
	"github.com/quanttide/qtcloud-operation-provider/internal/storage"
)

// RuleHandler 提供质检规则的 CRUD：读公开；新建、修改、删除需登录用户。
//
// 规则是共享标准，不是个人提交的事实，所以改删不按建档人限制，审计四键记录操作人。
type RuleHandler struct {
	store   *storage.RuleStorage
	auth    *identity.Client
	authOff bool
}

// NewRuleHandler 构造质检规则处理器。
func NewRuleHandler(s *storage.RuleStorage, auth *identity.Client, authOff bool) *RuleHandler {
	return &RuleHandler{store: s, auth: auth, authOff: authOff}
}

// Register 挂上质检规则路由。
func (h *RuleHandler) Register(mux *http.ServeMux) {
	mux.HandleFunc("GET /rules", h.List)
	mux.HandleFunc("GET /rules/{id}", h.Get)
	mux.HandleFunc("POST /rules", h.Create)
	mux.HandleFunc("PUT /rules/{id}", h.Update)
	mux.HandleFunc("DELETE /rules/{id}", h.Delete)
}

// List GET /rules：公开只读，可用 ?target= 过滤对象层。
func (h *RuleHandler) List(w http.ResponseWriter, r *http.Request) {
	target := strings.TrimSpace(r.URL.Query().Get("target"))
	if target != "" && !quality.IsValidTarget(target) {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", "target 必须是 feedback、story、relation 或 map")
		return
	}
	var (
		items []*storage.RuleRecord
		err   error
	)
	if target == "" {
		items, err = h.store.List()
	} else {
		items, err = h.store.ListByTarget(target)
	}
	if err != nil {
		writeRuleStorageError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, items)
}

// Get GET /rules/{id}：公开只读。
func (h *RuleHandler) Get(w http.ResponseWriter, r *http.Request) {
	item, err := h.store.Get(r.PathValue("id"))
	if err != nil {
		writeRuleStorageError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, item)
}

// rulePayload 是新建与更新规则的请求体；id 与审计属性由服务端生成。
type rulePayload struct {
	Target   string           `json:"target"`
	Key      string           `json:"key"`
	Title    string           `json:"title"`
	Question string           `json:"question"`
	Severity quality.Severity `json:"severity"`
}

// normalizeRulePayload 清理字段并校验，返回空串表示通过。
func normalizeRulePayload(in *rulePayload) string {
	in.Target = strings.TrimSpace(in.Target)
	in.Key = strings.TrimSpace(in.Key)
	in.Title = strings.TrimSpace(in.Title)
	in.Question = strings.TrimSpace(in.Question)
	in.Severity = quality.Severity(strings.TrimSpace(string(in.Severity)))

	if !quality.IsValidTarget(in.Target) {
		return "target 必须是 feedback、story、relation 或 map"
	}
	if in.Key == "" {
		return "key 不能为空"
	}
	if in.Title == "" {
		return "title 不能为空"
	}
	if in.Question == "" {
		return "question 不能为空"
	}
	if in.Severity == "" {
		in.Severity = quality.SeverityHard
	}
	if in.Severity != quality.SeverityHard && in.Severity != quality.SeveritySoft {
		return "severity 必须是 hard 或 soft"
	}
	return ""
}

// keyConflict 判断 key 是否已被别的规则占用。
func (h *RuleHandler) keyConflict(key, excludeID string) (bool, error) {
	items, err := h.store.List()
	if err != nil {
		return false, err
	}
	for _, item := range items {
		if item.Key == key && item.ID != excludeID {
			return true, nil
		}
	}
	return false, nil
}

// Create POST /rules：登录用户新建。
func (h *RuleHandler) Create(w http.ResponseWriter, r *http.Request) {
	user, ok := requireUser(h.auth, h.authOff, w, r)
	if !ok {
		return
	}
	var in rulePayload
	if err := decodeJSON(r, &in); err != nil {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", "请求体不是合法 JSON")
		return
	}
	if msg := normalizeRulePayload(&in); msg != "" {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", msg)
		return
	}
	taken, err := h.keyConflict(in.Key, "")
	if err != nil {
		writeRuleStorageError(w, err)
		return
	}
	if taken {
		httpx.WriteError(w, httpx.Flat, http.StatusConflict, "duplicate_rule", "规则 key 已存在："+in.Key)
		return
	}
	now := auditStamp()
	created, err := h.store.Create(&storage.RuleRecord{
		Target:    in.Target,
		Key:       in.Key,
		Title:     in.Title,
		Question:  in.Question,
		Severity:  in.Severity,
		CreatedBy: user.Sub,
		UpdatedBy: user.Sub,
		CreatedAt: now,
		UpdatedAt: now,
	})
	if err != nil {
		writeRuleStorageError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusCreated, created)
}

// Update PUT /rules/{id}：登录用户替换可编辑字段。
func (h *RuleHandler) Update(w http.ResponseWriter, r *http.Request) {
	user, ok := requireUser(h.auth, h.authOff, w, r)
	if !ok {
		return
	}
	id := r.PathValue("id")
	item, err := h.store.Get(id)
	if err != nil {
		writeRuleStorageError(w, err)
		return
	}
	var in rulePayload
	if err := decodeJSON(r, &in); err != nil {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", "请求体不是合法 JSON")
		return
	}
	if msg := normalizeRulePayload(&in); msg != "" {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", msg)
		return
	}
	taken, err := h.keyConflict(in.Key, id)
	if err != nil {
		writeRuleStorageError(w, err)
		return
	}
	if taken {
		httpx.WriteError(w, httpx.Flat, http.StatusConflict, "duplicate_rule", "规则 key 已存在："+in.Key)
		return
	}
	item.Target = in.Target
	item.Key = in.Key
	item.Title = in.Title
	item.Question = in.Question
	item.Severity = in.Severity
	item.UpdatedBy = user.Sub
	item.UpdatedAt = auditStamp()
	updated, err := h.store.Update(id, item)
	if err != nil {
		writeRuleStorageError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, updated)
}

// Delete DELETE /rules/{id}：登录用户删除。
func (h *RuleHandler) Delete(w http.ResponseWriter, r *http.Request) {
	_, ok := requireUser(h.auth, h.authOff, w, r)
	if !ok {
		return
	}
	id := r.PathValue("id")
	if _, err := h.store.Get(id); err != nil {
		writeRuleStorageError(w, err)
		return
	}
	if err := h.store.Delete(id); err != nil {
		writeRuleStorageError(w, err)
		return
	}
	httpx.WriteNoContent(w)
}

// writeRuleStorageError 把规则仓储错误映射成对外响应。
func writeRuleStorageError(w http.ResponseWriter, err error) {
	if errors.Is(err, corestorage.ErrNotFound) {
		httpx.WriteError(w, httpx.Flat, http.StatusNotFound, "not_found", "规则不存在")
		return
	}
	httpx.WriteError(w, httpx.Flat, http.StatusInternalServerError, "internal_error", err.Error())
}
