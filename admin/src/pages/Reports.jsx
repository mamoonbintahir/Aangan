import { useState } from 'react';
import { api } from '../api.js';
import { useList, fmtDate, pkr } from '../hooks.js';
import { Pager, State } from '../components.jsx';

const REASONS = {
  scam: 'Scam / fake', prohibited_species: 'Protected / banned animal', welfare: 'Animal welfare',
  wrong_info: 'Wrong info', offensive: 'Offensive', other: 'Other',
};

export default function Reports() {
  const [status, setStatus] = useState('open');
  const list = useList('/admin/reports', { status });
  const [busy, setBusy] = useState('');

  const resolve = async (r, action) => {
    setBusy(r.id);
    try {
      await api(`/admin/reports/${r.id}`, {
        method: 'PATCH',
        body: action === 'remove'
          ? { status: 'actioned', removeListing: true, resolution: 'Listing removed' }
          : { status: 'dismissed', resolution: 'No violation' },
      });
      await list.reload();
    } catch (e) {
      alert(e.message);
    } finally {
      setBusy('');
    }
  };

  return (
    <>
      <h1>Reports</h1>
      <div className="toolbar">
        <select value={status} onChange={(e) => setStatus(e.target.value)} aria-label="Status">
          <option value="open">Open</option>
          <option value="actioned">Actioned</option>
          <option value="dismissed">Dismissed</option>
        </select>
      </div>
      <State loading={list.loading} error={list.error} empty={!list.items.length}>
        <table>
          <thead><tr><th>Reported</th><th>Reason</th><th>Target</th><th>Reporter</th>{status === 'open' && <th>Action</th>}</tr></thead>
          <tbody>
            {list.items.map((r) => (
              <tr key={r.id}>
                <td>{fmtDate(r.createdAt)}</td>
                <td><span className={`badge ${r.reason === 'prohibited_species' || r.reason === 'welfare' ? 'bad' : ''}`}>{REASONS[r.reason] || r.reason}</span>
                  {r.details && <div className="muted">“{r.details}”</div>}</td>
                <td>{r.target ? <>{r.target.title}<div className="muted">{r.target.categoryKey} · {r.target.city} · {pkr(r.target.price)} · {r.target.status}</div></> : <span className="muted">{r.targetType} {r.targetId}</span>}</td>
                <td>{r.reporter?.name || '—'}<div className="muted">{r.reporter?.phone}</div></td>
                {status === 'open' && (
                  <td className="row">
                    {r.targetType === 'listing' && <button className="danger" disabled={busy === r.id} onClick={() => resolve(r, 'remove')}>Remove listing</button>}
                    <button className="secondary" disabled={busy === r.id} onClick={() => resolve(r, 'dismiss')}>Dismiss</button>
                  </td>
                )}
              </tr>
            ))}
          </tbody>
        </table>
        <Pager {...list} />
      </State>
    </>
  );
}
