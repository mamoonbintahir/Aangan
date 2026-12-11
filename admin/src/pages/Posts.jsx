import { useState } from 'react';
import { api } from '../api.js';
import { useList, fmtDate } from '../hooks.js';
import { Pager, State } from '../components.jsx';

// Community feed moderation: remove or restore posts (reported first).
export default function Posts() {
  const [status, setStatus] = useState('');
  const [reported, setReported] = useState(false);
  const list = useList('/admin/posts', { status, reported: reported ? 'true' : '' });

  const setPostStatus = async (p, next) => {
    if (next === 'removed' && !confirm('Remove this post from the community feed?')) return;
    try {
      await api(`/admin/posts/${p.id}`, { method: 'PATCH', body: { status: next } });
      await list.reload();
    } catch (e) {
      alert(e.message);
    }
  };

  return (
    <>
      <h1>Community posts</h1>
      <div className="toolbar">
        <select value={status} onChange={(e) => setStatus(e.target.value)} aria-label="Status">
          <option value="">All statuses</option>
          <option value="active">Active</option>
          <option value="removed">Removed</option>
        </select>
        <label className="inline"><input type="checkbox" checked={reported} onChange={(e) => setReported(e.target.checked)} /> Reported only</label>
      </div>
      <State loading={list.loading} error={list.error} empty={!list.items.length}>
        <table>
          <thead><tr><th>Photo</th><th>Post</th><th>Author</th><th>Status</th><th>Likes / comments</th><th>Reports</th><th /></tr></thead>
          <tbody>
            {list.items.map((p) => (
              <tr key={p.id}>
                <td>{p.photos?.[0] ? <img src={p.photos[0]} alt="" width="64" height="64" style={{ objectFit: 'cover', borderRadius: 8 }} /> : '—'}</td>
                <td>{p.text ? p.text.slice(0, 200) : <span className="muted">(photo post)</span>}
                  {p.animal && <div className="muted">Shared: {p.animal.name || p.animal.categoryKey}{p.animal.breed ? ` · ${p.animal.breed}` : ''}</div>}
                  <div className="muted">{fmtDate(p.createdAt)}</div></td>
                <td>{p.author?.name}<div className="muted">{p.author?.phone}</div></td>
                <td><span className={`badge ${p.status === 'removed' ? 'bad' : 'good'}`}>{p.status}</span></td>
                <td>{p.likeCount} / {p.commentCount}</td>
                <td>{p.reportCount || 0}</td>
                <td>
                  {p.status === 'active' && <button className="danger" onClick={() => setPostStatus(p, 'removed')}>Remove</button>}
                  {p.status === 'removed' && <button className="secondary" onClick={() => setPostStatus(p, 'active')}>Restore</button>}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
        <Pager {...list} />
      </State>
    </>
  );
}
