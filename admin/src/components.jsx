export function Pager({ page, setPage, meta }) {
  if (!meta || (!meta.hasMore && page === 1)) return null;
  return (
    <div className="pager">
      <button className="secondary" disabled={page <= 1} onClick={() => setPage(page - 1)}>Previous</button>
      <span className="muted">Page {page}{meta.total !== undefined ? ` · ${meta.total} total` : ''}</span>
      <button className="secondary" disabled={!meta.hasMore} onClick={() => setPage(page + 1)}>Next</button>
    </div>
  );
}

export function State({ loading, error, empty, children }) {
  if (loading) return <p className="muted">Loading…</p>;
  if (error) return <p className="error">{error}</p>;
  if (empty) return <p className="muted">Nothing here.</p>;
  return children;
}
