// Package quality 提供写入前的显式质检规则与基于 DeepSeek 的规则判定。
package quality

// Severity 是规则违反后的处置力度。
type Severity string

const (
	// SeverityHard 表示硬性规则，违反即拒绝写入。
	SeverityHard Severity = "hard"
	// SeveritySoft 表示软性规则，留给后续分级处置；当前默认规则都为 hard。
	SeveritySoft Severity = "soft"
)

// 规则作用的对象层。
const (
	TargetFeedback = "feedback"
	TargetStory    = "story"
	TargetRelation = "relation"
	TargetMap      = "map"
)

// IsValidTarget 判断 target 是否在已知对象层里。
func IsValidTarget(target string) bool {
	switch target {
	case TargetFeedback, TargetStory, TargetRelation, TargetMap:
		return true
	}
	return false
}

// FeedbackRule 是反馈的一条显式质检规则。
type FeedbackRule struct {
	Key      string
	Title    string
	Question string
	Severity Severity
}

// StoryRule 是用户故事的一条显式质检规则。
type StoryRule struct {
	Key      string
	Title    string
	Question string
	Severity Severity
}

// MapRule 是用户故事地图的一条显式质检规则。
type MapRule struct {
	Key      string
	Title    string
	Question string
	Severity Severity
}

// RelationRule 是反馈—用户故事关联的一条显式质检规则。
type RelationRule struct {
	Key      string
	Title    string
	Question string
	Severity Severity
}

// DefaultFeedbackRules 返回首次播种到存储里的反馈默认规则。
func DefaultFeedbackRules() []FeedbackRule {
	return []FeedbackRule{
		{
			Key:      "feedback.judgement",
			Title:    "只收判断",
			Question: "内容是创始人对软件体验好不好用、有没有价值的判断，而不是让软件去做某件事的指令或提示词、待办、纯情绪宣泄或未经转述的第三方意见吗？",
			Severity: SeverityHard,
		},
		{
			Key:      "feedback.single-judgement",
			Title:    "一处判断",
			Question: "这条反馈只承载一处判断吗？单独拿出来能指清说的是哪一处体验，指代完整、不依赖相邻条目吗？",
			Severity: SeverityHard,
		},
		{
			Key:      "feedback.raw-shape",
			Title:    "原话形态",
			Question: "正文保持原话形态吗？没有标题、摘要、归类、评分等加工痕迹，也没有把原话改写成书面结论或补进原话没有的事实吗？",
			Severity: SeverityHard,
		},
	}
}

// DefaultStoryRules 返回首次播种到存储里的用户故事默认规则。
func DefaultStoryRules() []StoryRule {
	return []StoryRule{
		{
			Key:      "story.three-parts",
			Title:    "三段成立",
			Question: "谁、要什么、为什么三段各自成立吗？who 是角色，what 是一句能说清的能力，why 是拿到后换到的收益，what 与 why 不互相重复吗？",
			Severity: SeverityHard,
		},
		{
			Key:      "story.single-capability",
			Title:    "单个能力",
			Question: "这条故事只讲一个能力吗？不把多个互不相干的能力捆进 what，具体环节约束留在验收里吗？",
			Severity: SeverityHard,
		},
		{
			Key:      "story.criteria-decidable",
			Title:    "验收可判",
			Question: "每条验收都落在具体场景里、能判出通过或不过吗？没有“更完善、更方便、更好用”这类无法判定的话吗？",
			Severity: SeverityHard,
		},
	}
}

// DefaultRelationRules 返回首次播种到存储里的关联默认规则。
func DefaultRelationRules() []RelationRule {
	return []RelationRule{
		{
			Key:      "relation.support",
			Title:    "反馈支撑故事",
			Question: "这条反馈确实支撑这条用户故事吗？故事的主张能从反馈原话中找到对应判断或前提，而不是无关配对或仅字面重叠吗？",
			Severity: SeverityHard,
		},
	}
}

// DefaultMapRules 返回首次播种到存储里的用户故事地图默认规则。
func DefaultMapRules() []MapRule {
	return []MapRule{
		{
			Key:      "map.journey-axis",
			Title:    "横轴是旅程",
			Question: "旅程位置按用户完成目标的过程从左向右、按 parent 分层吗？每个位置是一段用户旅程，而不是功能模块、团队分工或版本批次吗？",
			Severity: SeverityHard,
		},
		{
			Key:      "map.label-shape",
			Title:    "名字是短名词短语",
			Question: "旅程位置名与落在其上的故事名都是一行读得完的短名词短语吗？没有把句子、总结、验收或反馈原话塞进名字吗？",
			Severity: SeverityHard,
		},
	}
}
