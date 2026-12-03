import { useEffect, useState } from 'react';
import { api } from '../api.js';
import { State } from '../components.jsx';

const empty = { key: '', group: 'birds', en: '', ur: '', emoji: '🐾', breeds: '', reproDays: '' };

export default function Categories() {
  const [items, setItems] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [form, setForm] = useState(empty);
  const [editing, setEditing] = useState(null); // category id

  const load = () => {
    setLoading(true);
    api('/admin/categories')
      .then(({ data }) => setItems(data))
      .catch((e) => setError(e.message))
      .finally(() => setLoading(false));
  };
  useEffect(load, []);

  const toBody = (f) => ({
    group: f.group,
    en: f.en.trim(),
    ur: f.ur.trim(),
    emoji: f.emoji.trim() || '🐾',
    breeds: f.breeds.split(',').map((b) => b.trim()).filter(Boolean),
    reproDays: f.reproDays === '' ? null : Number(f.reproDays),
  });

  const save = async (e) => {
    e.preventDefault();
    setError('');
    try {
      if (editing) await api(`/admin/categories/${editing}`, { method: 'PATCH', body: toBody(form) });
      else await api('/admin/categories', { method: 'POST', body: { key: form.key.trim(), ...toBody(form) } });
      setForm(empty);
      setEditing(null);
      load();
    } catch (err) {
      setError(err.code === 'duplicate' ? 'That key already exists.' : err.message);
    }
  };

  const toggle = async (c) => {
    await api(`/admin/categories/${c.id}`, { method: 'PATCH', body: { active: !c.active } }).catch((e) => alert(e.message));
    load();
  };

  return (
    <>
      <h1>Categories &amp; breeds</h1>
      <form className="card stack" onSubmit={save} style={{ marginBottom: 16 }}>
        <strong>{editing ? 'Edit category' : 'Add category'}</strong>
        <div className="row" style={{ flexWrap: 'wrap' }}>
          {!editing && <input placeholder="key (e.g. ducks)" value={form.key} onChange={(e) => setForm({ ...form, key: e.target.value })} required pattern="[a-z][a-z0-9_]{1,39}" />}
          <select value={form.group} onChange={(e) => setForm({ ...form, group: e.target.value })} aria-label="Group">
            <option value="birds">Birds</option>
            <option value="livestock">Livestock</option>
          </select>
          <input placeholder="English name" value={form.en} onChange={(e) => setForm({ ...form, en: e.target.value })} required />
          <input placeholder="اردو نام" dir="rtl" value={form.ur} onChange={(e) => setForm({ ...form, ur: e.target.value })} required />
          <input placeholder="Emoji" value={form.emoji} onChange={(e) => setForm({ ...form, emoji: e.target.value })} style={{ width: 80 }} />
        </div>
        <input placeholder="Breeds, comma separated" value={form.breeds} onChange={(e) => setForm({ ...form, breeds: e.target.value })} />
        <input type="number" min="1" max="400" placeholder="Gestation / incubation days (new categories)" title="Override the built-in gestation or incubation days used for expected birth / hatch dates" value={form.reproDays} onChange={(e) => setForm({ ...form, reproDays: e.target.value })} />
        <div className="notice">Only add species that are legal to keep and trade in Pakistan.</div>
        {error && <p className="error">{error}</p>}
        <div className="row">
          <button type="submit">{editing ? 'Save changes' : 'Add category'}</button>
          {editing && <button type="button" className="secondary" onClick={() => { setEditing(null); setForm(empty); }}>Cancel</button>}
        </div>
      </form>
      <State loading={loading} error="" empty={!items.length}>
        <table>
          <thead><tr><th /><th>Category</th><th>Group</th><th>Breeds</th><th>Days</th><th>Status</th><th /></tr></thead>
          <tbody>
            {items.map((c) => (
              <tr key={c.id}>
                <td style={{ fontSize: 22 }}>{c.emoji}</td>
                <td><strong>{c.en}</strong> · <span dir="rtl">{c.ur}</span><div className="muted">{c.key}</div></td>
                <td>{c.group}</td>
                <td className="muted">{c.breeds.join(', ')}</td>
                <td>{c.reproDays ?? <span className="muted">default</span>}</td>
                <td><span className={`badge ${c.active ? 'good' : 'bad'}`}>{c.active ? 'active' : 'hidden'}</span></td>
                <td className="row">
                  <button className="secondary" onClick={() => { setEditing(c.id); setForm({ key: c.key, group: c.group, en: c.en, ur: c.ur, emoji: c.emoji, breeds: c.breeds.join(', '), reproDays: c.reproDays ?? '' }); window.scrollTo(0, 0); }}>Edit</button>
                  <button className="secondary" onClick={() => toggle(c)}>{c.active ? 'Hide' : 'Show'}</button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </State>
    </>
  );
}
