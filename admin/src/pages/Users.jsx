import { useState } from 'react';
import { api } from '../api.js';
import { useList, fmtDate } from '../hooks.js';
import { Pager, State } from '../components.jsx';

export default function Users({ me }) {
  const [q, setQ] = useState('');
  const [status, setStatus] = useState('');
  const list = useList('/admin/users', { q, status });

  const update = async (u, body, confirmText) => {
    if (confirmText && !confirm(confirmText)) return;
    try {
      await api(`/admin/users/${u.id}`, { method: 'PATCH', body });
      await list.reload();
    } catch (e) {
      alert(e.message);
    }
  };

  return (
    <>
      <h1>Users</h1>
      <div className="toolbar">
        <input placeholder="Name, phone, city or email" value={q} onChange={(e) => setQ(e.target.value)} />
        <select value={status} onChange={(e) => setStatus(e.target.value)} aria-label="Status">
          <option value="">All</option>
          <option value="active">Active</option>
          <option value="suspended">Suspended</option>
        </select>
      </div>
      <State loading={list.loading} error={list.error} empty={!list.items.length}>
        <table>
          <thead><tr><th>User</th><th>City</th><th>Joined</th><th>Role</th><th>Status</th><th /></tr></thead>
          <tbody>
            {list.items.map((u) => (
              <tr key={u.id}>
                <td><strong>{u.name || '—'}</strong><div className="muted">{u.phone || u.email}</div></td>
                <td>{u.city || '—'}</td>
                <td>{fmtDate(u.createdAt)}</td>
                <td>
                  {me.role === 'admin' && u.id !== me.id ? (
                    <select value={u.role} onChange={(e) => update(u, { role: e.target.value }, `Change role to ${e.target.value}?`)} aria-label="Role">
                      <option value="user">user</option>
                      <option value="moderator">moderator</option>
                      <option value="admin">admin</option>
                    </select>
                  ) : u.role}
                </td>
                <td><span className={`badge ${u.status === 'suspended' ? 'bad' : 'good'}`}>{u.status}</span></td>
                <td>
                  {u.id !== me.id && (u.status === 'active'
                    ? <button className="danger" onClick={() => update(u, { status: 'suspended' }, 'Suspend this user? Their listings will be hidden.')}>Suspend</button>
                    : <button className="secondary" onClick={() => update(u, { status: 'active' })}>Activate</button>)}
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
