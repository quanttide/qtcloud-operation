package handler

import (
	"log"
	"net/http"
	"strings"

	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/httpx"
	quanttide_operation "github.com/quanttide/quanttide-operation-toolkit/packages/go/pkg"

	"github.com/quanttide/qtcloud-operation-provider/internal/quality"
	"github.com/quanttide/qtcloud-operation-provider/internal/storage"
)

// acceptQuality 把质检结果落成对外响应：通过返回 true；有违规拒绝写入（422 quality_rejected），
// 质检服务或规则读取出错不接收写入（503 quality_unavailable）。
func acceptQuality(w http.ResponseWriter, violations []quality.Violation, err error) bool {
	if err != nil {
		writeQualityUnavailable(w, err)
		return false
	}
	if len(violations) == 0 {
		return true
	}
	parts := make([]string, 0, len(violations))
	for _, v := range violations {
		parts = append(parts, v.Rule+"："+v.Reason)
	}
	httpx.WriteJSON(w, http.StatusUnprocessableEntity, map[string]any{
		"error":      "quality_rejected",
		"message":    strings.Join(parts, "；"),
		"violations": violations,
	})
	return false
}

// writeQualityUnavailable 在质检或规则读取失败时拒绝写入。
func writeQualityUnavailable(w http.ResponseWriter, err error) {
	log.Printf("质检调用失败：%v", err)
	httpx.WriteError(w, httpx.Flat, http.StatusServiceUnavailable, "quality_unavailable", "质检服务不可用，未接收本次写入")
}

// loadFeedbackRules 取当前反馈规则；规则仓储为空（仅测试）时回退到默认规则。
func loadFeedbackRules(rs *storage.RuleStorage) ([]quality.FeedbackRule, error) {
	if rs == nil {
		return quality.DefaultFeedbackRules(), nil
	}
	rules, err := rs.FeedbackRules()
	if err != nil {
		return nil, err
	}
	if len(rules) == 0 {
		log.Printf("警告：反馈质检规则为空，本次写入直接放行")
	}
	return rules, nil
}

// loadStoryRules 取当前用户故事规则。
func loadStoryRules(rs *storage.RuleStorage) ([]quality.StoryRule, error) {
	if rs == nil {
		return quality.DefaultStoryRules(), nil
	}
	rules, err := rs.StoryRules()
	if err != nil {
		return nil, err
	}
	if len(rules) == 0 {
		log.Printf("警告：用户故事质检规则为空，本次写入直接放行")
	}
	return rules, nil
}

// loadRelationRules 取当前关联规则。
func loadRelationRules(rs *storage.RuleStorage) ([]quality.RelationRule, error) {
	if rs == nil {
		return quality.DefaultRelationRules(), nil
	}
	rules, err := rs.RelationRules()
	if err != nil {
		return nil, err
	}
	if len(rules) == 0 {
		log.Printf("警告：关联质检规则为空，本次写入直接放行")
	}
	return rules, nil
}

// loadMapRules 取当前用户故事地图规则。
func loadMapRules(rs *storage.RuleStorage) ([]quality.MapRule, error) {
	if rs == nil {
		return quality.DefaultMapRules(), nil
	}
	rules, err := rs.MapRules()
	if err != nil {
		return nil, err
	}
	if len(rules) == 0 {
		log.Printf("警告：地图质检规则为空，本次写入直接放行")
	}
	return rules, nil
}

// judgeFeedback 在写入反馈前跑质检；返回 false 表示已写出拒绝响应。
func judgeFeedback(w http.ResponseWriter, judge quality.Judge, rs *storage.RuleStorage, r *http.Request, content string) bool {
	if judge == nil {
		return true
	}
	rules, err := loadFeedbackRules(rs)
	if err != nil {
		writeQualityUnavailable(w, err)
		return false
	}
	violations, err := judge.ReviewFeedback(r.Context(), content, rules)
	return acceptQuality(w, violations, err)
}

// judgeStory 在写入用户故事前跑质检。
func judgeStory(w http.ResponseWriter, judge quality.Judge, rs *storage.RuleStorage, r *http.Request, story quanttide_operation.Story) bool {
	if judge == nil {
		return true
	}
	rules, err := loadStoryRules(rs)
	if err != nil {
		writeQualityUnavailable(w, err)
		return false
	}
	violations, err := judge.ReviewStory(r.Context(), story, rules)
	return acceptQuality(w, violations, err)
}

// judgeRelation 在建立关联前跑质检。
func judgeRelation(w http.ResponseWriter, judge quality.Judge, rs *storage.RuleStorage, r *http.Request, feedback quanttide_operation.Feedback, story quanttide_operation.Story) bool {
	if judge == nil {
		return true
	}
	rules, err := loadRelationRules(rs)
	if err != nil {
		writeQualityUnavailable(w, err)
		return false
	}
	violations, err := judge.ReviewRelation(r.Context(), feedback, story, rules)
	return acceptQuality(w, violations, err)
}
