import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { api } from '../api.js';

export default function Dashboard() {
  const [s, setS] = useState(null);
  const [error, setError] = useState('');

  useEffect(() => {
    api('/admin/stats').then(({ data }) => setS(data)).catch((e) => setError(e.message));
  }, []);

  if (error) return <p className="error">{error}</p>;
  if (!s) return <p className="muted">Loading…</p>;

  const stats = [
    ['Users', s.users], ['New users (7 days)', s.newUsers], ['Active listings', s.activeListings],
    ['New listings (7 days)', s.newListings], ['Sold', s.soldListings], ['Open reports', s.openReports],
    ['Community posts', s.posts ?? 0], ['Breeding records', s.breedingRecords ?? 0],
    ['Animals recorded', s.animals], ['AI conversations', s.conversations], ['New feedback', s.newFeedback],
  ];

  return (
    <>
      <h1>Dashboard</h1>
      {!s.aiConfigured && (
        <div className="notice">OPENAI_API_KEY is not set on the server: the app gives basic built-in answers and voice is off.</div>
      )}
      {s.openReports > 0 && (
        <div className="notice">{s.openReports} report(s) waiting. <Link to="/reports">Review now</Link></div>
      )}
      <div className="grid">
        {stats.map(([l, n]) => (
          <div className="card stat" key={l}><div className="n">{n}</div><div className="l">{l}</div></div>
        ))}
      </div>
      <h2>Active listings by category</h2>
      <table>
        <thead><tr><th>Category</th><th>Listings</th></tr></thead>
        <tbody>
          {s.listingsByCategory.map((c) => <tr key={c.categoryKey}><td>{c.categoryKey}</td><td>{c.count}</td></tr>)}
          {s.listingsByCategory.length === 0 && <tr><td colSpan={2} className="muted">No active listings yet.</td></tr>}
        </tbody>
      </table>
    </>
  );
}
