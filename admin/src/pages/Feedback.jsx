import { api } from '../api.js';
import { useList, fmtDate } from '../hooks.js';
import { Pager, State } from '../components.jsx';

export default function Feedback() {
  const list = useList('/admin/feedback');
  const markRead = async (f) => {
    await api(`/admin/feedback/${f.id}`, { method: 'PATCH', body: { status: 'read' } }).catch((e) => alert(e.message));
    list.reload();
  };
  return (
    <>
      <h1>Feedback</h1>
      <State loading={list.loading} error={list.error} empty={!list.items.length}>
        <table>
          <thead><tr><th>Date</th><th>From</th><th>Message</th><th /></tr></thead>
          <tbody>
            {list.items.map((f) => (
              <tr key={f.id}>
                <td>{fmtDate(f.createdAt)}</td>
                <td>{f.user?.name || 'Deleted user'}<div className="muted">{f.user?.phone}</div></td>
                <td style={{ whiteSpace: 'pre-wrap' }}>{f.message}</td>
                <td>{f.status === 'new' ? <button className="secondary" onClick={() => markRead(f)}>Mark read</button> : <span className="badge">read</span>}</td>
              </tr>
            ))}
          </tbody>
        </table>
        <Pager {...list} />
      </State>
    </>
  );
}
