package handler

import (
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/quanttide/qtcloud-operation-provider/internal/quality"
	"github.com/quanttide/qtcloud-operation-provider/internal/storage"
	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/httpx"
	corestorage "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/storage"
	quanttide_operation "github.com/quanttide/quanttide-operation-toolkit/packages/go/pkg"
)

// FeedbackHandler 提供反馈的 CRUD：读公开；写需登录用户（任何持有有效凭据的账号）；
// 改、删只限提交者本人。本地联调关闭账号系统时放行。
//
// 反馈实体直接复用产品运营标准库的 quanttide_operation.Feedback（id、content），
// 不再在 provider 里另立一份模型。
type FeedbackHandler struct {
	store   *storage.FeedbackStore
	rules   *storage.RuleStorage
	judge   quality.Judge
	auth    *identity.Client
	authOff bool
}

// NewFeedbackHandler 构造反馈处理器。
func NewFeedbackHandler(s *storage.FeedbackStore, rules *storage.RuleStorage, judge quality.Judge, auth *identity.Client, authOff bool) *FeedbackHandler {
	return &FeedbackHandler{store: s, rules: rules, judge: judge, auth: auth, authOff: authOff}
}

// Register 挂上反馈路由。
func (h *FeedbackHandler) Register(mux *http.ServeMux) {
	mux.HandleFunc("GET /feedbacks", h.List)
	mux.HandleFunc("GET /feedbacks/{id}", h.Get)
	mux.HandleFunc("POST /feedbacks", h.Create)
	mux.HandleFunc("PUT /feedbacks/{id}", h.Update)
	mux.HandleFunc("DELETE /feedbacks/{id}", h.Delete)
}

// List GET /feedbacks：公开只读。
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

// auditZone 是审计时间戳的时区。规格示例用 +08:00，固定东八区，不随宿主环境漂移。
var auditZone = time.FixedZone("CST", 8*60*60)

// auditStamp 返回规格要求的 ISO 8601 日期时间（带时区偏移）。
func auditStamp() string { return time.Now().In(auditZone).Format(time.RFC3339) }

// createPayload 是新建反馈的请求体；id 与审计属性由服务端生成。
type createPayload struct {
	Content  string `json:"content"`
	Business string `json:"business"`
	Product  string `json:"product"`
}

// Create POST /feedbacks：登录用户新建。
func (h *FeedbackHandler) Create(w http.ResponseWriter, r *http.Request) {
	user, ok := requireUser(h.auth, h.authOff, w, r)
	if !ok {
		return
	}
	var in createPayload
	if err := decodeJSON(r, &in); err != nil {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", "请求体不是合法 JSON")
		return
	}
	if msg := validateContent(in.Content); msg != "" {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", msg)
		return
	}
	if !judgeFeedback(w, h.judge, h.rules, r, in.Content) {
		return
	}
	now := auditStamp()
	created, err := h.store.Create(&storage.FeedbackRecord{
		Feedback: quanttide_operation.Feedback{
			Content:   in.Content,
			CreatedBy: user.Sub,
			UpdatedBy: user.Sub,
			CreatedAt: now,
			UpdatedAt: now,
		},
		Business: in.Business,
		Product:  in.Product,
	})
	if err != nil {
		writeStoreError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusCreated, created)
}

// updatePayload 是局部更新补丁：只改出现的字段。
type updatePayload struct {
	Content  *string `json:"content"`
	Business *string `json:"business"`
	Product  *string `json:"product"`
}

// Update PUT /feedbacks/{id}：登录用户局部更新，仅限提交者本人。
func (h *FeedbackHandler) Update(w http.ResponseWriter, r *http.Request) {
	user, ok := requireUser(h.auth, h.authOff, w, r)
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
	if in.Content != nil {
		item.Content = *in.Content
	}
	if in.Business != nil {
		item.Business = *in.Business
	}
	if in.Product != nil {
		item.Product = *in.Product
	}
	if msg := validateContent(item.Content); msg != "" {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", msg)
		return
	}
	if !owns(item, user) {
		writeNotAuthor(w, "反馈")
		return
	}
	if in.Content != nil && !judgeFeedback(w, h.judge, h.rules, r, item.Content) {
		return
	}
	// created_* 保留原值（存量记录缺失就不补，不伪造建档人）；只刷更新面。
	item.UpdatedBy = user.Sub
	item.UpdatedAt = auditStamp()
	updated, err := h.store.Update(id, item)
	if err != nil {
		writeStoreError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, updated)
}

// Delete DELETE /feedbacks/{id}：登录用户删除，仅限提交者本人。
func (h *FeedbackHandler) Delete(w http.ResponseWriter, r *http.Request) {
	user, ok := requireUser(h.auth, h.authOff, w, r)
	if !ok {
		return
	}
	id := r.PathValue("id")
	item, err := h.store.Get(id)
	if err != nil {
		writeStoreError(w, err)
		return
	}
	if !owns(item, user) {
		writeNotAuthor(w, "反馈")
		return
	}
	if err := h.store.Delete(id); err != nil {
		writeStoreError(w, err)
		return
	}
	httpx.WriteNoContent(w)
}

// owns 判定当前用户是否是这条反馈的提交者。
//
// 反馈是原话，除了提交者本人，谁都不该改写；账号系统关闭（本地联调）时
// 建当人与当前用户都为空，两侧相等，联调路径不受影响。
func owns(item *storage.FeedbackRecord, user identity.User) bool {
	return item.CreatedBy == user.Sub
}

// writeNotAuthor 拒绝对非本人提交的记录做改写。
func writeNotAuthor(w http.ResponseWriter, noun string) {
	httpx.WriteError(w, httpx.Flat, http.StatusForbidden, "not_author", "只能改自己提交的"+noun)
}

// validateContent 校验反馈正文，返回空串表示通过。
//
// 反馈只存原话，正文为必填；保存时保留原样、不去空白，与规格「一字不改」一致。
func validateContent(content string) string {
	if strings.TrimSpace(content) == "" {
		return "content 不能为空"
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
