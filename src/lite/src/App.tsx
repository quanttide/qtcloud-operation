import { useEffect, useMemo, useState } from 'react'
import { fetchFeedbacks, fetchMe, isMine, type Feedback, type Me } from './feedback'
import './App.css'

type View = '反馈' | '我的'

const TOKEN_KEY = 'qtcloud_token'

function FeedbackCard({
  feedback,
  onOpen,
}: {
  feedback: Feedback
  onOpen: (feedback: Feedback) => void
}) {
  const when = feedback.updated_at || feedback.created_at
  return (
    <article className="card">
      <button type="button" className="cardBody" onClick={() => onOpen(feedback)}>
        <h2>{feedback.title}</h2>
        <p className="desc">{feedback.description}</p>
      </button>
      <span className="meta">
        {feedback.created_by || '—'}
        {when ? ` · ${when}` : ''}
      </span>
    </article>
  )
}

function FeedbackDetail({ feedback, onClose }: { feedback: Feedback; onClose: () => void }) {
  return (
    <section className="detail" aria-labelledby="detail-title">
      <div className="detailHead">
        <h2 id="detail-title">{feedback.title}</h2>
        <button type="button" className="ghost" onClick={onClose}>
          关闭
        </button>
      </div>
      <p className="desc">{feedback.description}</p>
      <pre className="content">{feedback.content.trim() ? feedback.content : '（暂无正文）'}</pre>
      <footer className="meta">
        创建 {feedback.created_by || '—'} · {feedback.created_at || '—'}
        {feedback.updated_by ? ` · 更新 ${feedback.updated_by} · ${feedback.updated_at}` : ''}
      </footer>
    </section>
  )
}

export default function App() {
  const [view, setView] = useState<View>('反馈')
  const [items, setItems] = useState<Feedback[] | null>(null)
  const [error, setError] = useState('')
  const [selected, setSelected] = useState<Feedback | null>(null)
  const [token, setToken] = useState(() => localStorage.getItem(TOKEN_KEY) ?? '')
  const [draftToken, setDraftToken] = useState('')
  const [me, setMe] = useState<Me | null>(null)
  const [meError, setMeError] = useState('')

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

  useEffect(() => {
    if (!token) {
      setMe(null)
      setMeError('')
      return
    }
    let active = true
    fetchMe(token)
      .then((user) => {
        if (active) setMe(user)
      })
      .catch((err: unknown) => {
        if (active) {
          setMe(null)
          setMeError(err instanceof Error ? err.message : '身份校验失败')
        }
      })
    return () => {
      active = false
    }
  }, [token])

  const mine = useMemo(() => (items ?? []).filter((f) => me !== null && isMine(f, me)), [items, me])

  const shown = view === '我的' ? mine : (items ?? [])

  const saveToken = () => {
    const next = draftToken.trim()
    setToken(next)
    if (next) localStorage.setItem(TOKEN_KEY, next)
    else localStorage.removeItem(TOKEN_KEY)
  }

  const clearToken = () => {
    setToken('')
    setDraftToken('')
    localStorage.removeItem(TOKEN_KEY)
  }

  return (
    <main className="wrap">
      <header>
        <h1>量潮产品运营 · 反馈</h1>
        <p className="sub">收集反馈、发掘价值。反馈以卡片展示标题与摘要，点开看完整正文。</p>
      </header>

      <nav className="tabs" aria-label="切换视图">
        {(['反馈', '我的'] as View[]).map((tab) => (
          <button
            key={tab}
            type="button"
            className={tab === view ? 'tab on' : 'tab'}
            aria-pressed={tab === view}
            onClick={() => setView(tab)}
          >
            {tab}
          </button>
        ))}
      </nav>

      {view === '我的' && (
        <section className="card mine">
          {me ? (
            <p>
              已登录：{me.nickname || me.username || me.sub}
              <button type="button" className="ghost" onClick={clearToken}>
                退出
              </button>
            </p>
          ) : (
            <div className="login">
              <p>粘贴 qtcloud-auth 访问令牌，查看你提交的反馈。</p>
              <input
                type="password"
                value={draftToken}
                placeholder="Bearer 令牌"
                onChange={(e) => setDraftToken(e.target.value)}
              />
              <button type="button" className="tab on" onClick={saveToken}>
                登录
              </button>
              {meError && <p className="error">{meError}</p>}
            </div>
          )}
        </section>
      )}

      {items === null && error === '' && <p className="empty">加载中…</p>}
      {error !== '' && <p className="empty">{error}</p>}
      {items !== null && shown.length === 0 && (
        <p className="empty">
          {view === '我的' ? (me ? '你还没有提交过反馈。' : '登录后查看你提交的反馈。') : '还没有反馈。'}
        </p>
      )}

      <div className="grid">
        {shown.map((feedback) => (
          <FeedbackCard key={feedback.id} feedback={feedback} onOpen={setSelected} />
        ))}
      </div>

      {selected && <FeedbackDetail feedback={selected} onClose={() => setSelected(null)} />}
    </main>
  )
}
