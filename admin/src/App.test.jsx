import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';
import { vi, beforeEach, test, expect } from 'vitest';
import App from './App.jsx';

const json = (data, status = 200) =>
  Promise.resolve({ ok: status < 300, status, json: () => Promise.resolve(status < 300 ? { success: true, data } : { success: false, error: { code: 'unauthorized', message: 'Wrong email or password' } }) });

beforeEach(() => {
  sessionStorage.clear();
  globalThis.fetch = vi.fn();
});

test('shows login, rejects wrong password, then signs in to the dashboard', async () => {
  fetch
    .mockImplementationOnce(() => json(null, 401))
    .mockImplementationOnce(() => json({ token: 't', user: { id: '1', email: 'a@b.c', role: 'admin' } }))
    .mockImplementation((url) => {
      if (String(url).includes('/admin/stats')) {
        return json({ users: 5, newUsers: 1, activeListings: 3, newListings: 2, soldListings: 1, openReports: 2, animals: 4, conversations: 6, newFeedback: 0, listingsByCategory: [{ categoryKey: 'goats', count: 3 }], aiConfigured: false });
      }
      return json([]);
    });

  render(<MemoryRouter><App /></MemoryRouter>);
  fireEvent.change(screen.getByLabelText('Email'), { target: { value: 'a@b.c' } });
  fireEvent.change(screen.getByLabelText('Password'), { target: { value: 'nope' } });
  fireEvent.click(screen.getByRole('button', { name: 'Sign in' }));
  expect((await screen.findByRole('alert')).textContent).toContain('Wrong email or password');

  fireEvent.click(screen.getByRole('button', { name: 'Sign in' }));
  expect(await screen.findByText('Dashboard', { selector: 'h1' })).toBeTruthy();
  await waitFor(() => expect(screen.getByText('Open reports')).toBeTruthy());
  expect(screen.getByText(/OPENAI_API_KEY is not set/)).toBeTruthy();
  expect(screen.getByText('AI & safety')).toBeTruthy(); // admin-only menu
  expect(sessionStorage.getItem('aangan_admin_token')).toBe('t');
});

test('moderators do not see admin-only sections', async () => {
  sessionStorage.setItem('aangan_admin_token', 'tok');
  fetch.mockImplementation((url) => {
    if (String(url).includes('/admin/me')) return json({ id: '2', email: 'm@b.c', role: 'moderator' });
    if (String(url).includes('/admin/stats')) return json({ users: 0, newUsers: 0, activeListings: 0, newListings: 0, soldListings: 0, openReports: 0, animals: 0, conversations: 0, newFeedback: 0, listingsByCategory: [], aiConfigured: true });
    return json([]);
  });
  render(<MemoryRouter><App /></MemoryRouter>);
  expect(await screen.findByText('Reports')).toBeTruthy();
  expect(screen.queryByText('AI & safety')).toBeNull();
  expect(screen.queryByText(/Categories/)).toBeNull();
});
