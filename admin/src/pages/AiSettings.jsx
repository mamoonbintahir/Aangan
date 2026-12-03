import { useEffect, useState } from 'react';
import { api } from '../api.js';

function AiConfig() {
  const [cfg, setCfg] = useState(null);
  const [msg, setMsg] = useState('');

  useEffect(() => {
    api('/admin/ai-config').then(({ data }) => setCfg(data)).catch((e) => setMsg(e.message));
  }, []);

  if (!cfg) return <p className="muted">{msg || 'Loading…'}</p>;

  const save = async () => {
    setMsg('');
    try {
      const { providerConfigured: _p, ...body } = cfg;
      const { data } = await api('/admin/ai-config', {
        method: 'PUT',
        body: { ...body, temperature: Number(body.temperature), maxHistory: Number(body.maxHistory) },
      });
      setCfg({ ...data, providerConfigured: cfg.providerConfigured });
      setMsg('Saved.');
    } catch (e) {
      setMsg(e.message);
    }
  };

  return (
    <div className="card stack">
      {!cfg.providerConfigured && <div className="notice">OPENAI_API_KEY is not set on the server. The app falls back to basic answers and voice is unavailable.</div>}
      <label className="inline"><input type="checkbox" checked={cfg.enabled} onChange={(e) => setCfg({ ...cfg, enabled: e.target.checked })} /> AI answers enabled</label>
      <label className="inline"><input type="checkbox" checked={cfg.voiceEnabled} onChange={(e) => setCfg({ ...cfg, voiceEnabled: e.target.checked })} /> Urdu voice (speech-to-text / text-to-speech)</label>
      <label className="inline"><input type="checkbox" checked={cfg.visionEnabled} onChange={(e) => setCfg({ ...cfg, visionEnabled: e.target.checked })} /> Photo questions</label>
      <div className="row" style={{ flexWrap: 'wrap' }}>
        <label>Model (empty = server default)<input value={cfg.model} onChange={(e) => setCfg({ ...cfg, model: e.target.value })} placeholder="gpt-4o-mini" /></label>
        <label>Temperature<input type="number" step="0.1" min="0" max="1.2" value={cfg.temperature} onChange={(e) => setCfg({ ...cfg, temperature: e.target.value })} /></label>
        <label>Previous messages sent<input type="number" min="0" max="30" value={cfg.maxHistory} onChange={(e) => setCfg({ ...cfg, maxHistory: e.target.value })} /></label>
      </div>
      <label>Extra instructions (added to the safety prompt, cannot remove it)
        <textarea value={cfg.extraInstructions} onChange={(e) => setCfg({ ...cfg, extraInstructions: e.target.value })} maxLength={2000} />
      </label>
      <div className="row"><button onClick={save}>Save AI settings</button><span className="muted">{msg}</span></div>
    </div>
  );
}

function Knowledge() {
  const [items, setItems] = useState([]);
  const [form, setForm] = useState({ title: '', body: '', categories: '', source: '', language: 'en' });
  const [error, setError] = useState('');
  const load = () => api('/admin/knowledge').then(({ data }) => setItems(data)).catch((e) => setError(e.message));
  useEffect(() => {
    load();
  }, []);

  const add = async (e) => {
    e.preventDefault();
    setError('');
    try {
      await api('/admin/knowledge', {
        method: 'POST',
        body: {
          title: form.title, body: form.body, language: form.language, source: form.source || undefined,
          categories: form.categories.split(',').map((c) => c.trim()).filter(Boolean),
        },
      });
      setForm({ title: '', body: '', categories: '', source: '', language: 'en' });
      load();
    } catch (err) {
      setError(err.message);
    }
  };

  const setStatus = async (k, status) => {
    await api(`/admin/knowledge/${k.id}`, { method: 'PATCH', body: { status } }).catch((e) => alert(e.message));
    load();
  };
  const remove = async (k) => {
    if (!confirm(`Delete "${k.title}"?`)) return;
    await api(`/admin/knowledge/${k.id}`, { method: 'DELETE' }).catch((e) => alert(e.message));
    load();
  };

  return (
    <>
      <p className="muted">Active notes are given to the AI as trusted references. Add vet-reviewed sources; drafts are not used.</p>
      <form className="card stack" onSubmit={add}>
        <input placeholder="Title" value={form.title} onChange={(e) => setForm({ ...form, title: e.target.value })} required minLength={3} />
        <textarea placeholder="Guidance text" value={form.body} onChange={(e) => setForm({ ...form, body: e.target.value })} required minLength={10} />
        <div className="row" style={{ flexWrap: 'wrap' }}>
          <input placeholder="Category keys (e.g. goats, sheep)" value={form.categories} onChange={(e) => setForm({ ...form, categories: e.target.value })} />
          <input placeholder="Source (e.g. vet name / publication)" value={form.source} onChange={(e) => setForm({ ...form, source: e.target.value })} />
          <select value={form.language} onChange={(e) => setForm({ ...form, language: e.target.value })} aria-label="Language"><option value="en">English</option><option value="ur">Urdu</option></select>
        </div>
        {error && <p className="error">{error}</p>}
        <div><button type="submit">Add note</button></div>
      </form>
      <table style={{ marginTop: 12 }}>
        <thead><tr><th>Note</th><th>Categories</th><th>Status</th><th /></tr></thead>
        <tbody>
          {items.map((k) => (
            <tr key={k.id}>
              <td><strong>{k.title}</strong><div className="muted">{k.body.slice(0, 160)}</div>{k.source && <div className="muted">Source: {k.source}</div>}</td>
              <td className="muted">{k.categories.join(', ') || 'general'}</td>
              <td><span className={`badge ${k.status === 'active' ? 'good' : ''}`}>{k.status}</span></td>
              <td className="row">
                <button className="secondary" onClick={() => setStatus(k, k.status === 'active' ? 'draft' : 'active')}>{k.status === 'active' ? 'Make draft' : 'Activate'}</button>
                <button className="danger" onClick={() => remove(k)}>Delete</button>
              </td>
            </tr>
          ))}
          {items.length === 0 && <tr><td colSpan={4} className="muted">No notes yet.</td></tr>}
        </tbody>
      </table>
    </>
  );
}

function Restricted() {
  const [text, setText] = useState('');
  const [msg, setMsg] = useState('');
  useEffect(() => {
    api('/admin/restricted-keywords').then(({ data }) => setText(data.join('\n'))).catch((e) => setMsg(e.message));
  }, []);
  const save = async () => {
    try {
      const keywords = text.split('\n').map((k) => k.trim()).filter((k) => k.length >= 2);
      const { data } = await api('/admin/restricted-keywords', { method: 'PUT', body: { keywords } });
      setText(data.join('\n'));
      setMsg(`Saved ${data.length} keywords.`);
    } catch (e) {
      setMsg(e.message);
    }
  };
  return (
    <div className="card stack">
      <p className="muted">Listings whose title, breed or description contain one of these words (English, Roman Urdu or Urdu, whole words) are rejected. One per line.</p>
      <textarea style={{ minHeight: 220 }} value={text} onChange={(e) => setText(e.target.value)} />
      <div className="row"><button onClick={save}>Save list</button><span className="muted">{msg}</span></div>
    </div>
  );
}

export default function AiSettings() {
  return (
    <>
      <h1>AI &amp; safety</h1>
      <h2>AI assistant</h2>
      <AiConfig />
      <h2>Knowledge sources</h2>
      <Knowledge />
      <h2>Protected species blocklist</h2>
      <Restricted />
    </>
  );
}
