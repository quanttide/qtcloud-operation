package quality_test

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	quanttide_operation "github.com/quanttide/quanttide-operation-toolkit/packages/go/pkg"

	"github.com/quanttide/qtcloud-operation-provider/internal/quality"
)

// chatMessageView 是测试侧解码的对话消息。
type chatMessageView struct {
	Role    string `json:"role"`
	Content string `json:"content"`
}

// chatRequestView 是测试侧解码的质检请求体。
type chatRequestView struct {
	Model          string            `json:"model"`
	Messages       []chatMessageView `json:"messages"`
	Temperature    float64           `json:"temperature"`
	ResponseFormat struct {
		Type string `json:"type"`
	} `json:"response_format"`
}

// capturedChat 记录假服务收到的一次请求。
type capturedChat struct {
	Path        string
	Auth        string
	ContentType string
	DecodeErr   error
	Body        chatRequestView
}

// chatResponseBody 拼一个 OpenAI 兼容的对话响应，content 是模型返回的文本。
func chatResponseBody(content string) []byte {
	body, _ := json.Marshal(map[string]any{
		"choices": []map[string]any{
			{"message": map[string]any{"role": "assistant", "content": content}},
		},
	})
	return body
}

// fakeDeepSeek 起一个假 DeepSeek 服务：把收到的请求送进 channel，并按 content 回包。
func fakeDeepSeek(t *testing.T, content string) (*httptest.Server, <-chan capturedChat) {
	t.Helper()
	ch := make(chan capturedChat, 1)
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var body chatRequestView
		err := json.NewDecoder(r.Body).Decode(&body)
		ch <- capturedChat{
			Path:        r.URL.Path,
			Auth:        r.Header.Get("Authorization"),
			ContentType: r.Header.Get("Content-Type"),
			DecodeErr:   err,
			Body:        body,
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write(chatResponseBody(content))
	}))
	t.Cleanup(srv.Close)
	return srv, ch
}

func TestDeepSeekReviewFeedbackRequestAndViolations(t *testing.T) {
	srv, captured := fakeDeepSeek(t, `{"violations":[{"rule":"feedback.judgement","reason":"这是待办不是判断"}]}`)
	j := quality.NewDeepSeekJudge("sk-test", srv.URL+"/", quality.DefaultDeepSeekModel)

	got, err := j.ReviewFeedback(context.Background(), "帮我写一份周报", quality.DefaultFeedbackRules())
	if err != nil {
		t.Fatalf("ReviewFeedback: %v", err)
	}
	if len(got) != 1 || got[0].Rule != "feedback.judgement" || got[0].Reason != "这是待办不是判断" {
		t.Fatalf("violations = %v", got)
	}

	req := <-captured
	if req.DecodeErr != nil {
		t.Fatalf("请求体不是合法 JSON：%v", req.DecodeErr)
	}
	if req.Path != "/chat/completions" {
		t.Errorf("path = %q，期望 /chat/completions", req.Path)
	}
	if req.Auth != "Bearer sk-test" {
		t.Errorf("Authorization = %q", req.Auth)
	}
	if req.ContentType != "application/json" {
		t.Errorf("Content-Type = %q", req.ContentType)
	}
	if req.Body.Model != quality.DefaultDeepSeekModel {
		t.Errorf("model = %q", req.Body.Model)
	}
	if req.Body.Temperature != 0 {
		t.Errorf("temperature = %v，期望 0", req.Body.Temperature)
	}
	if req.Body.ResponseFormat.Type != "json_object" {
		t.Errorf("response_format.type = %q，期望 json_object", req.Body.ResponseFormat.Type)
	}
	if len(req.Body.Messages) != 2 || req.Body.Messages[0].Role != "system" || req.Body.Messages[1].Role != "user" {
		t.Fatalf("messages 结构不对：%v", req.Body.Messages)
	}
	if !strings.Contains(req.Body.Messages[0].Content, "json") {
		t.Errorf("system 提示词应包含 json：%s", req.Body.Messages[0].Content)
	}
	user := req.Body.Messages[1].Content
	for _, want := range []string{
		"反馈", "帮我写一份周报",
		"feedback.judgement", "feedback.single-judgement", "feedback.raw-shape",
		"只收判断", "hard",
	} {
		if !strings.Contains(user, want) {
			t.Errorf("user 提示词缺 %q：%s", want, user)
		}
	}
}

func TestDeepSeekReviewStoryPasses(t *testing.T) {
	srv, captured := fakeDeepSeek(t, `{"violations":[]}`)
	j := quality.NewDeepSeekJudge("sk-test", srv.URL, quality.DefaultDeepSeekModel)

	story := quanttide_operation.Story{
		Name:  "new-course-diagnosis",
		Label: "新课衔接诊断",
		Story: quanttide_operation.StoryBody{
			Who:  "课程负责人",
			What: "在衔接关系未定时诊断新课的衔接断层",
			Why:  "不必先想清衔接蓝图就能判断新课该补什么",
		},
		Criteria: []quanttide_operation.Criterion{
			{Given: "课程云里已有两门课", Then: "报出至少一处衔接断层"},
		},
	}
	got, err := j.ReviewStory(context.Background(), story, quality.DefaultStoryRules())
	if err != nil {
		t.Fatalf("ReviewStory: %v", err)
	}
	if len(got) != 0 {
		t.Fatalf("violations = %v，期望空", got)
	}

	req := <-captured
	user := req.Body.Messages[len(req.Body.Messages)-1].Content
	for _, want := range []string{
		"用户故事", "new-course-diagnosis", "新课衔接诊断", "课程负责人",
		"story.three-parts", "story.single-capability", "story.criteria-decidable", "hard",
	} {
		if !strings.Contains(user, want) {
			t.Errorf("user 提示词缺 %q：%s", want, user)
		}
	}
}

func TestDeepSeekReviewRelationPasses(t *testing.T) {
	srv, captured := fakeDeepSeek(t, `{"violations":[]}`)
	j := quality.NewDeepSeekJudge("sk-test", srv.URL, quality.DefaultDeepSeekModel)

	feedback := quanttide_operation.Feedback{Content: "新课衔接断层看不出来"}
	story := quanttide_operation.Story{Name: "new-course-diagnosis", Label: "新课衔接诊断"}
	got, err := j.ReviewRelation(context.Background(), feedback, story, quality.DefaultRelationRules())
	if err != nil {
		t.Fatalf("ReviewRelation: %v", err)
	}
	if len(got) != 0 {
		t.Fatalf("violations = %v，期望空", got)
	}

	req := <-captured
	user := req.Body.Messages[len(req.Body.Messages)-1].Content
	for _, want := range []string{
		"关联", "新课衔接断层看不出来", "new-course-diagnosis", "relation.support", "hard",
	} {
		if !strings.Contains(user, want) {
			t.Errorf("user 提示词缺 %q：%s", want, user)
		}
	}
}

func TestDeepSeekReviewEmptyRulesSkipsCall(t *testing.T) {
	called := false
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		called = true
		w.WriteHeader(http.StatusInternalServerError)
	}))
	t.Cleanup(srv.Close)

	j := quality.NewDeepSeekJudge("sk-test", srv.URL, quality.DefaultDeepSeekModel)
	got, err := j.ReviewFeedback(context.Background(), "原话", nil)
	if err != nil || len(got) != 0 {
		t.Fatalf("无规则时应直接通过：violations=%v err=%v", got, err)
	}
	if called {
		t.Error("无规则时不应调用 DeepSeek")
	}
}

func TestDeepSeekReviewParsesFencedAndCleansViolations(t *testing.T) {
	content := "```json\n" + `{"violations":[{"rule":"feedback.raw-shape","reason":"有加工"},{"rule":"feedback.raw-shape","reason":"重复"},{"rule":" ","reason":"空键"},{"rule":"feedback.judgement","reason":"  "}]}` + "\n```"
	srv, _ := fakeDeepSeek(t, content)
	j := quality.NewDeepSeekJudge("sk-test", srv.URL, quality.DefaultDeepSeekModel)

	got, err := j.ReviewFeedback(context.Background(), "原话", quality.DefaultFeedbackRules())
	if err != nil {
		t.Fatalf("ReviewFeedback: %v", err)
	}
	if len(got) != 1 || got[0].Rule != "feedback.raw-shape" || got[0].Reason != "有加工" {
		t.Fatalf("violations = %v", got)
	}
}

func TestDeepSeekReviewReturnsErrorOnNon2xx(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusInternalServerError)
		_, _ = w.Write([]byte(`{"error":"boom"}`))
	}))
	t.Cleanup(srv.Close)

	j := quality.NewDeepSeekJudge("sk-test", srv.URL, quality.DefaultDeepSeekModel)
	_, err := j.ReviewFeedback(context.Background(), "原话", quality.DefaultFeedbackRules())
	if err == nil {
		t.Fatal("非 2xx 应返回 error")
	}
	if !strings.Contains(err.Error(), "500") || !strings.Contains(err.Error(), "boom") {
		t.Errorf("error 应带状态码与响应片段：%v", err)
	}
}

func TestDeepSeekReviewReturnsErrorOnInvalidJSON(t *testing.T) {
	cases := []struct {
		name    string
		content string
	}{
		{"非 JSON 文本", "这不是 json"},
		{"半截 JSON", `{"violations":[}`},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			srv, _ := fakeDeepSeek(t, tc.content)
			j := quality.NewDeepSeekJudge("sk-test", srv.URL, quality.DefaultDeepSeekModel)
			if _, err := j.ReviewFeedback(context.Background(), "原话", quality.DefaultFeedbackRules()); err == nil {
				t.Fatal("非法 JSON 应返回 error")
			}
		})
	}
}

func TestDeepSeekReviewReturnsErrorOnEmptyResponse(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusOK)
	}))
	t.Cleanup(srv.Close)

	j := quality.NewDeepSeekJudge("sk-test", srv.URL, quality.DefaultDeepSeekModel)
	if _, err := j.ReviewFeedback(context.Background(), "原话", quality.DefaultFeedbackRules()); err == nil {
		t.Fatal("空响应应返回 error")
	}
}
