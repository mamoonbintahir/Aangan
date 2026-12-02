import { useEffect, useState } from 'react';
import { NavLink, Navigate, Route, Routes, useNavigate } from 'react-router-dom';
import { api, session, setUnauthorizedHandler } from './api.js';
import Login from './pages/Login.jsx';
import Dashboard from './pages/Dashboard.jsx';
import Users from './pages/Users.jsx';
import Listings from './pages/Listings.jsx';
import Posts from './pages/Posts.jsx';
import Reports from './pages/Reports.jsx';
import Categories from './pages/Categories.jsx';
import AiSettings from './pages/AiSettings.jsx';
import Feedback from './pages/Feedback.jsx';

export default function App() {
  const [me, setMe] = useState(null);
  const [checking, setChecking] = useState(Boolean(session.token));
  const navigate = useNavigate();

  useEffect(() => {
    setUnauthorizedHandler(() => {
      setMe(null);
      navigate('/login');
    });
    if (!session.token) return;
    api('/admin/me')
      .then(({ data }) => setMe(data))
      .catch(() => session.clear())
      .finally(() => setChecking(false));
  }, [navigate]);

  if (checking) return <p style={{ padding: 24 }}>Loading…</p>;
  if (!me) {
    return (
      <Routes>
        <Route path="*" element={<Login onLogin={(user) => { setMe(user); navigate('/'); }} />} />
      </Routes>
    );
  }

  const isAdmin = me.role === 'admin';
  const logout = () => {
    session.clear();
    setMe(null);
  };

  return (
    <div className="layout">
      <nav className="sidebar">
        <div className="brand">Aangan<small>Admin panel</small></div>
        <NavLink to="/" end>Dashboard</NavLink>
        <NavLink to="/reports">Reports</NavLink>
        <NavLink to="/listings">Listings</NavLink>
        <NavLink to="/posts">Community posts</NavLink>
        <NavLink to="/users">Users</NavLink>
        <NavLink to="/feedback">Feedback</NavLink>
        {isAdmin && <NavLink to="/categories">Categories &amp; breeds</NavLink>}
        {isAdmin && <NavLink to="/ai">AI &amp; safety</NavLink>}
        <div className="spacer" />
        <div className="who">{me.email}<br />{me.role}</div>
        <button className="secondary" onClick={logout}>Log out</button>
      </nav>
      <main>
        <Routes>
          <Route path="/" element={<Dashboard />} />
          <Route path="/reports" element={<Reports />} />
          <Route path="/listings" element={<Listings />} />
          <Route path="/posts" element={<Posts />} />
          <Route path="/users" element={<Users me={me} />} />
          <Route path="/feedback" element={<Feedback />} />
          {isAdmin && <Route path="/categories" element={<Categories />} />}
          {isAdmin && <Route path="/ai" element={<AiSettings />} />}
          <Route path="*" element={<Navigate to="/" />} />
        </Routes>
      </main>
    </div>
  );
}
