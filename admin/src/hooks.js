import { useCallback, useEffect, useState } from 'react';
import { api } from './api.js';

/** Loads a (paged) list and exposes reload / page controls. */
export function useList(path, query = {}) {
  const [items, setItems] = useState([]);
  const [meta, setMeta] = useState({});
  const [page, setPage] = useState(1);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const key = JSON.stringify(query);

  const load = useCallback(async () => {
    setLoading(true);
    setError('');
    try {
      const res = await api(path, { query: { ...JSON.parse(key), page, limit: 20 } });
      setItems(res.data || []);
      setMeta(res.meta || {});
    } catch (e) {
      setError(e.message);
    } finally {
      setLoading(false);
    }
  }, [path, key, page]);

  useEffect(() => {
    load();
  }, [load]);
  useEffect(() => setPage(1), [key]);

  return { items, meta, page, setPage, loading, error, reload: load };
}

export const fmtDate = (d) => (d ? new Date(d).toLocaleString('en-GB', { dateStyle: 'medium', timeStyle: 'short' }) : '');
export const pkr = (n) => `Rs ${Number(n || 0).toLocaleString('en-US')}`;
