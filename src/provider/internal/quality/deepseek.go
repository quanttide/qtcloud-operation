package quality

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"strings"
	"time"

	quanttide_operation "github.com/quanttide/quanttide-operation-toolkit/packages/go/pkg"
)

// DefaultDeepSeekBaseURL 是 DeepSeek OpenAI 兼容接口的默认基址。
const DefaultDeepSeekBaseURL = "https://api.deepseek.com"

// DefaultDeepSeekModel 是默认的 DeepSeek 模型。
const DefaultDeepSeekModel = "deepseek-chat"

// Violation 是模型判定出来的一条违规。
type Violation struct {
	Rule   string `json:"rule"`
	Reason string `json:"reason"`
}

// Judge 是按规则审查写入内容的质检接口。
type Judge interface {
	ReviewFeedback(ctx context.Context, content string, rules []FeedbackRule) ([]Violation, error)
	ReviewStory(ctx context.Context, story quanttide_operation.Story, rules []StoryRule) ([]Violation, error)
	ReviewRelation(ctx context.Context, feedback quanttide_operation.Feedback, story quanttide_operation.Story, rules []RelationRule) ([]Violation, error)
	ReviewMap(ctx context.Context, journeys []string, placements []MapPlacement, rules []MapRule) ([]Violation, error)
}

// DeepSeekJudge 通过 DeepSeek 的 OpenAI 兼容接口按规则审查内容。
type DeepSeekJudge struct {
	apiKey  string
	baseURL string
	model   string
	client  *http.Client
}

// NewDeepSeekJudge 构造 DeepSeek 质检器。
func NewDeepSeekJudge(apiKey, baseURL, model string) *DeepSeekJudge {
	return &DeepSeekJudge{
		apiKey:  apiKey,
		baseURL: strings.TrimRight(baseURL, "/"),
		model:   model,
		client:  &http.Client{Timeout: 30 * time.Second},
	}
}

// reviewSystemPrompt 要求模型只按给定规则审查并输出 JSON。
const reviewSystemPrompt = "你是量潮产品运营的质检员。只按用户给出的规则逐条审查，不补充规则之外的判断。" +
	"只输出 json，不要输出解释或其它文字，格式为 {\"violations\":[{\"rule\":\"<规则键>\",\"reason\":\"<中文理由>\"}]}；" +
	"全部通过时 violations 为空数组 []。rule 必须是给定规则键之一，reason 用中文说明原因。"

// chatMessage 是 OpenAI 兼容对话消息。
type chatMessage struct {
	Role    string `json:"role"`
	Content string `json:"content"`
}

// responseFormat 固定要求 JSON 输出。
type responseFormat struct {
	Type string `json:"type"`
}

// chatRequest 是 OpenAI 兼容对话请求体。
type chatRequest struct {
	Model          string         `json:"model"`
	Messages       []chatMessage  `json:"messages"`
	Temperature    float64        `json:"temperature"`
	ResponseFormat responseFormat `json:"response_format"`
}

// chatResponse 是 OpenAI 兼容对话响应体中本轮关心的部分。
type chatResponse struct {
	Choices []struct {
		Message struct {
			Content string `json:"content"`
		} `json:"message"`
	} `json:"choices"`
}

// judgeOutput 是模型输出的 JSON 结构。
type judgeOutput struct {
	Violations []Violation `json:"violations"`
}

// MapPlacement 是送给模型审查的一个落点：旅程位置路径与故事名。
//
// 地图只记位置、不抄正文，所以质检看到的也只有名字，不送故事内容。
type MapPlacement struct {
	Journey string `json:"journey"`
	Story   string `json:"story"`
}

// storyView 是送给模型审查的用户故事内容面（不含 id 与审计键）。
type storyView struct {
	Name     string                          `json:"name"`
	Label    string                          `json:"label"`
	Story    quanttide_operation.StoryBody   `json:"story"`
	Criteria []quanttide_operation.Criterion `json:"criteria"`
}

// promptRule 是送给模型的规则行。
type promptRule struct {
	Key      string
	Title    string
	Question string
	Severity Severity
}

// feedbackPromptRules 把反馈规则转成提示词规则行。
func feedbackPromptRules(rules []FeedbackRule) []promptRule {
	out := make([]promptRule, 0, len(rules))
	for _, r := range rules {
		out = append(out, promptRule{Key: r.Key, Title: r.Title, Question: r.Question, Severity: r.Severity})
	}
	return out
}

// storyPromptRules 把用户故事规则转成提示词规则行。
func storyPromptRules(rules []StoryRule) []promptRule {
	out := make([]promptRule, 0, len(rules))
	for _, r := range rules {
		out = append(out, promptRule{Key: r.Key, Title: r.Title, Question: r.Question, Severity: r.Severity})
	}
	return out
}

// relationPromptRules 把关联规则转成提示词规则行。
func relationPromptRules(rules []RelationRule) []promptRule {
	out := make([]promptRule, 0, len(rules))
	for _, r := range rules {
		out = append(out, promptRule{Key: r.Key, Title: r.Title, Question: r.Question, Severity: r.Severity})
	}
	return out
}

// mapPromptRules 把用户故事地图规则转成提示词规则行。
func mapPromptRules(rules []MapRule) []promptRule {
	out := make([]promptRule, 0, len(rules))
	for _, r := range rules {
		out = append(out, promptRule{Key: r.Key, Title: r.Title, Question: r.Question, Severity: r.Severity})
	}
	return out
}

// rulesPrompt 把规则逐条写进提示词。
func rulesPrompt(rules []promptRule) string {
	var b strings.Builder
	b.WriteString("规则：\n")
	for i, r := range rules {
		fmt.Fprintf(&b, "%d. key=%s | title=%s | severity=%s | question=%s\n", i+1, r.Key, r.Title, r.Severity, r.Question)
	}
	b.WriteString("请逐条判断，违反的规则写入 violations，没有违反则 violations 为空数组。\n")
	return b.String()
}

// storyJSON 把用户故事的内容面编码为 JSON。
func storyJSON(story quanttide_operation.Story) (string, error) {
	raw, err := json.Marshal(storyView{
		Name:     story.Name,
		Label:    story.Label,
		Story:    story.Story,
		Criteria: story.Criteria,
	})
	if err != nil {
		return "", fmt.Errorf("编码用户故事失败：%w", err)
	}
	return string(raw), nil
}

// ReviewFeedback 按反馈规则审查反馈正文。
func (j *DeepSeekJudge) ReviewFeedback(ctx context.Context, content string, rules []FeedbackRule) ([]Violation, error) {
	if len(rules) == 0 {
		return nil, nil
	}
	prompt := "对象类型：反馈（原话）\n被评内容：\n" + content + "\n\n" +
		rulesPrompt(feedbackPromptRules(rules))
	return j.review(ctx, prompt)
}

// ReviewStory 按用户故事规则审查故事内容。
func (j *DeepSeekJudge) ReviewStory(ctx context.Context, story quanttide_operation.Story, rules []StoryRule) ([]Violation, error) {
	if len(rules) == 0 {
		return nil, nil
	}
	raw, err := storyJSON(story)
	if err != nil {
		return nil, err
	}
	prompt := "对象类型：用户故事\n被评内容（JSON）：\n" + raw + "\n\n" +
		rulesPrompt(storyPromptRules(rules))
	return j.review(ctx, prompt)
}

// ReviewRelation 按关联规则审查反馈是否支撑用户故事。
func (j *DeepSeekJudge) ReviewRelation(ctx context.Context, feedback quanttide_operation.Feedback, story quanttide_operation.Story, rules []RelationRule) ([]Violation, error) {
	if len(rules) == 0 {
		return nil, nil
	}
	raw, err := storyJSON(story)
	if err != nil {
		return nil, err
	}
	prompt := "对象类型：反馈—用户故事关联\n反馈正文：\n" + feedback.Content + "\n\n用户故事（JSON）：\n" + raw + "\n\n" +
		rulesPrompt(relationPromptRules(rules))
	return j.review(ctx, prompt)
}

// ReviewMap 按地图规则审查旅程骨架与落点。
func (j *DeepSeekJudge) ReviewMap(ctx context.Context, journeys []string, placements []MapPlacement, rules []MapRule) ([]Violation, error) {
	if len(rules) == 0 {
		return nil, nil
	}
	var b strings.Builder
	b.WriteString("对象类型：用户故事地图\n旅程位置（从左向右，用 > 表示子位置）：\n")
	for _, journey := range journeys {
		b.WriteString("- " + journey + "\n")
	}
	b.WriteString("\n落点（旅程位置 → 故事名）：\n")
	if len(placements) == 0 {
		b.WriteString("- （暂无落点）\n")
	}
	for _, p := range placements {
		b.WriteString("- " + p.Journey + " → " + p.Story + "\n")
	}
	b.WriteString("\n")
	b.WriteString(rulesPrompt(mapPromptRules(rules)))
	return j.review(ctx, b.String())
}

// review 调用 DeepSeek 对话接口并解析违规列表。
func (j *DeepSeekJudge) review(ctx context.Context, userPrompt string) ([]Violation, error) {
	body, err := json.Marshal(chatRequest{
		Model: j.model,
		Messages: []chatMessage{
			{Role: "system", Content: reviewSystemPrompt},
			{Role: "user", Content: userPrompt},
		},
		Temperature:    0,
		ResponseFormat: responseFormat{Type: "json_object"},
	})
	if err != nil {
		return nil, fmt.Errorf("编码质检请求失败：%w", err)
	}

	req, err := http.NewRequestWithContext(ctx, http.MethodPost, j.baseURL+"/chat/completions", bytes.NewReader(body))
	if err != nil {
		return nil, fmt.Errorf("构造质检请求失败：%w", err)
	}
	req.Header.Set("Authorization", "Bearer "+j.apiKey)
	req.Header.Set("Content-Type", "application/json")

	resp, err := j.client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("调用 DeepSeek 质检失败：%w", err)
	}
	defer resp.Body.Close()

	respBody, err := io.ReadAll(resp.Body)
	if err != nil {
		return nil, fmt.Errorf("读取 DeepSeek 质检响应失败：%w", err)
	}
	if resp.StatusCode < http.StatusOK || resp.StatusCode >= http.StatusMultipleChoices {
		return nil, fmt.Errorf("DeepSeek 质检返回状态 %d：%s", resp.StatusCode, responseSnippet(respBody))
	}
	if len(bytes.TrimSpace(respBody)) == 0 {
		return nil, fmt.Errorf("DeepSeek 质检响应为空")
	}

	var cr chatResponse
	if err := json.Unmarshal(respBody, &cr); err != nil {
		return nil, fmt.Errorf("解析 DeepSeek 响应失败：%w", err)
	}
	if len(cr.Choices) == 0 {
		return nil, fmt.Errorf("DeepSeek 响应缺少 choices")
	}
	content := strings.TrimSpace(cr.Choices[0].Message.Content)
	if content == "" {
		return nil, fmt.Errorf("DeepSeek 响应内容为空")
	}

	content = stripCodeFence(content)
	start := strings.Index(content, "{")
	end := strings.LastIndex(content, "}")
	if start < 0 || end < start {
		return nil, fmt.Errorf("DeepSeek 响应不是合法 json：%s", responseSnippet([]byte(content)))
	}

	var out judgeOutput
	if err := json.Unmarshal([]byte(content[start:end+1]), &out); err != nil {
		return nil, fmt.Errorf("解析 DeepSeek 质检结果失败：%w", err)
	}
	return cleanViolations(out.Violations), nil
}

// stripCodeFence 剥离模型输出可能带上的 ``` 代码围栏。
func stripCodeFence(content string) string {
	s := strings.TrimSpace(content)
	if !strings.HasPrefix(s, "```") {
		return s
	}
	s = strings.TrimPrefix(s, "```")
	if i := strings.IndexByte(s, '\n'); i >= 0 {
		s = s[i+1:]
	} else {
		s = strings.TrimPrefix(s, "json")
	}
	s = strings.TrimSpace(s)
	s = strings.TrimSuffix(s, "```")
	return strings.TrimSpace(s)
}

// cleanViolations 过滤键或理由为空白的违规，并按规则键去重（保留首个）。
func cleanViolations(items []Violation) []Violation {
	out := make([]Violation, 0, len(items))
	seen := make(map[string]bool, len(items))
	for _, item := range items {
		rule := strings.TrimSpace(item.Rule)
		reason := strings.TrimSpace(item.Reason)
		if rule == "" || reason == "" {
			continue
		}
		if seen[rule] {
			continue
		}
		seen[rule] = true
		out = append(out, Violation{Rule: rule, Reason: reason})
	}
	return out
}

// responseSnippet 截取响应体片段，避免错误信息过长。
func responseSnippet(body []byte) string {
	const limit = 512
	s := strings.TrimSpace(string(body))
	runes := []rune(s)
	if len(runes) > limit {
		return string(runes[:limit]) + "…"
	}
	return s
}
