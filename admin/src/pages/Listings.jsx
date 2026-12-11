import { useState } from 'react';
import { api } from '../api.js';
import { useList, fmtDate, pkr } from '../hooks.js';
import { Pager, State } from '../components.jsx';

export default function Listings() {
  const [q, setQ] = useState('');
  const [status, setStatus] = useState('');
  const [reported, setReported] = useState(false);
  const list = useList('/admin/listings', { q, status, reported: reported ? 'true' : '' });

  const setListingStatus = async (l, next) => {
    let reason;
    if (next === 'removed') {
      reason = prompt('Reason for removal (shown to staff only):', 'Violates marketplace rules');
      if (reason === null) return;
    }
    try {
      await api(`/admin/listings/${l.id}`, { method: 'PATCH', body: { status: next, reason } });
      await list.reload();
    } catch (e) {
      alert(e.message);
    }
  };

  return (
    <>
      <h1>Listings</h1>
      <div className="toolbar">
        <input placeholder="Search title" value={q} onChange={(e) => setQ(e.target.value)} />
        <select value={status} onChange={(e) => setStatus(e.target.value)} aria-label="Status">
          <option value="">All statuses</option>
          <option value="active">Active</option>
          <option value="sold">Sold</option>
          <option value="draft">Draft</option>
          <option value="removed">Removed</option>
        </select>
        <label className="inline"><input type="checkbox" checked={reported} onChange={(e) => setReported(e.target.checked)} /> Reported only</label>
      </div>
      <State loading={list.loading} error={list.error} empty={!list.items.length}>
        <table>
          <thead><tr><th>Photo</th><th>Listing</th><th>Seller</th><th>Status</th><th>Reports</th><th /></tr></thead>
          <tbody>
            {list.items.map((l) => (
              <tr key={l.id}>
                <td>{l.photos[0] ? <img src={l.photos[0]} alt="" width="64" height="64" style={{ objectFit: 'cover', borderRadius: 8 }} /> : '—'}</td>
                <td><strong>{l.title}</strong><div className="muted">{l.categoryKey}{l.breed ? ` · ${l.breed}` : ''} · {l.city} · {pkr(l.price)}</div>
                  <div className="muted">{fmtDate(l.createdAt)}</div>{l.description && <div className="muted">{l.description.slice(0, 140)}</div>}</td>
                <td>{l.seller?.name}<div className="muted">{l.seller?.phone}</div></td>
                <td><span className={`badge ${l.status === 'removed' ? 'bad' : l.status === 'active' ? 'good' : ''}`}>{l.status}</span>
                  {l.removedReason && <div className="muted">{l.removedReason}</div>}</td>
                <td>{l.reportCount || 0}</td>
                <td>
                  {l.status === 'active' && <button className="danger" onClick={() => setListingStatus(l, 'removed')}>Remove</button>}
                  {l.status === 'removed' && <button className="secondary" onClick={() => setListingStatus(l, 'active')}>Restore</button>}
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
