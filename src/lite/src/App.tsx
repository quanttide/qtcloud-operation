import { useEffect, useState, type FormEvent } from 'react'
import { useAuth } from 'react-quanttide-auth'
import { createFeedback, fetchFeedbacks, FeedbackApiError, type Feedback } from './feedback'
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

/** 账号区：未登录给账号密码表单，已登录显示账号与退出 */
function AccountBar() {
  const { token, info, infoError, login, logout, reload } = useAuth()
  const [username, setUsername] = useState('')
  const [password, setPassword] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  async function onSubmit(event: FormEvent) {
    event.preventDefault()
    if (!username.trim() || !password) {
      setError('账号和密码都要填')
      return
    }
    setBusy(true)
    setError('')
    try {
      await login(username.trim(), password)
      setUsername('')
      setPassword('')
    } catch (err) {
      setError(err instanceof Error ? err.message : '登录失败')
    } finally {
      setBusy(false)
    }
  }

  if (token) {
    return (
      <div className="account">
        <span className="meta">已登录：{info?.nickname || info?.username || '…'}</span>
        {infoError && (
          <button type="button" className="ghost" onClick={() => void reload()}>
            重新加载账号
          </button>
        )}
        <button type="button" className="ghost" onClick={logout}>
          退出
        </button>
      </div>
    )
  }

  return (
    <form className="login" onSubmit={(event) => void onSubmit(event)}>
      <input
        aria-label="账号"
        autoComplete="username"
        placeholder="账号"
        value={username}
        onChange={(event) => setUsername(event.target.value)}
      />
      <input
        aria-label="密码"
        type="password"
        autoComplete="current-password"
        placeholder="密码"
        value={password}
        onChange={(event) => setPassword(event.target.value)}
      />
      <button type="submit" className="tab" disabled={busy}>
        {busy ? '登录中…' : '登录'}
      </button>
      {error && <span className="error">{error}</span>}
    </form>
  )
}

/** 写一条反馈：原话照抄，登录后提交 */
function Composer({ onCreated }: { onCreated: (feedback: Feedback) => void }) {
  const { token, logout } = useAuth()
  const [draft, setDraft] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')

  async function onSubmit(event: FormEvent) {
    event.preventDefault()
    const content = draft.trim()
    if (!content) {
      setError('先写原话，再提交')
      return
    }
    if (!token) {
      setError('登录后才能提交')
      return
    }
    setBusy(true)
    setError('')
    setNotice('')
    try {
      const created = await createFeedback(content, token)
      onCreated(created)
      setDraft('')
      setNotice('已提交，已加到列表最前。')
    } catch (err) {
      if (err instanceof FeedbackApiError && err.code === 'unauthenticated') {
        logout()
      }
      setError(err instanceof Error ? err.message : '提交失败')
    } finally {
      setBusy(false)
    }
  }

  return (
    <form className="compose" onSubmit={(event) => void onSubmit(event)}>
      <h2>写一条反馈</h2>
      <p className="sub">原话照抄，不整理、不摘要；多句之间空一行。</p>
      <textarea
        aria-label="原话"
        rows={4}
        placeholder="把原话写在这里"
        value={draft}
        onChange={(event) => setDraft(event.target.value)}
      />
      <div className="composeFoot">
        <button type="submit" className="tab" disabled={busy || !draft.trim()}>
          {busy ? '提交中…' : '提交'}
        </button>
        {!token && <span className="meta">账号密码登录后可提交</span>}
        {notice && <span className="ok">{notice}</span>}
        {error && <span className="error">{error}</span>}
      </div>
    </form>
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
      <header className="head">
        <div>
          <h1>量潮产品运营 · 反馈</h1>
          <p className="sub">收集反馈、发掘价值。卡片展示原话摘要，点开看全文。</p>
        </div>
        <AccountBar />
      </header>

      <Composer onCreated={(feedback) => setItems((prev) => [feedback, ...(prev ?? [])])} />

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
