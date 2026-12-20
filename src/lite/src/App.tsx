import { useEffect, useState } from 'react'
import { fetchFeedbacks, type Feedback } from './feedback'
import './App.css'

function excerpt(content: string): string {
  const first = content.split('\n').find((line) => line.trim())?.trim() ?? ''
  return first.length > 80 ? `${first.slice(0, 80)}…` : first
}

function FeedbackCard({
  feedback,
  onOpen,
}: {
  feedback: Feedback
  onOpen: (feedback: Feedback) => void
}) {
  return (
    <article className="card">
      <button type="button" className="cardBody" onClick={() => onOpen(feedback)}>
        <p className="desc">{excerpt(feedback.content) || '（空）'}</p>
      </button>
      <span className="meta">{feedback.id}</span>
    </article>
  )
}

function FeedbackDetail({ feedback, onClose }: { feedback: Feedback; onClose: () => void }) {
  return (
    <section className="detail" aria-labelledby="detail-title">
      <div className="detailHead">
        <h2 id="detail-title">反馈</h2>
        <button type="button" className="ghost" onClick={onClose}>
          关闭
        </button>
      </div>
      <pre className="content">{feedback.content.trim() ? feedback.content : '（暂无正文）'}</pre>
      <footer className="meta">{feedback.id}</footer>
    </section>
  )
}

export default function App() {
  const [items, setItems] = useState<Feedback[] | null>(null)
  const [error, setError] = useState('')
  const [selected, setSelected] = useState<Feedback | null>(null)

  useEffect(() => {
    const controller = new AbortController()
    fetchFeedbacks(controller.signal)
      .then((rows) => setItems(rows))
      .catch((err: unknown) => {
        if (controller.signal.aborted) return
        setError(err instanceof Error ? err.message : '加载失败')
      })
    return () => controller.abort()
  }, [])

  return (
    <main className="wrap">
      <header>
        <h1>量潮产品运营 · 反馈</h1>
        <p className="sub">收集反馈、发掘价值。卡片展示原话摘要，点开看全文。</p>
      </header>

      {items === null && error === '' && <p className="empty">加载中…</p>}
      {error !== '' && <p className="empty">{error}</p>}
      {items !== null && items.length === 0 && <p className="empty">还没有反馈。</p>}

      <div className="grid">
        {(items ?? []).map((feedback) => (
          <FeedbackCard key={feedback.id} feedback={feedback} onOpen={setSelected} />
        ))}
      </div>

      {selected && <FeedbackDetail feedback={selected} onClose={() => setSelected(null)} />}
    </main>
  )
}
