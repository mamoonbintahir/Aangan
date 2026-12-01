/** Next occurrence of a reminder at or after `now` (null if a one-off is past). */
function nextOccurrence({ at, repeat }, now = new Date()) {
  let next = new Date(at);
  if (next >= now) return next;
  if (repeat === 'none') return null;
  // Jump close to `now` quickly for daily/weekly, then step.
  const stepDays = repeat === 'daily' ? 1 : repeat === 'weekly' ? 7 : 0;
  if (stepDays) {
    const steps = Math.floor((now - next) / (stepDays * 86400000));
    next = new Date(next.getTime() + steps * stepDays * 86400000);
    while (next < now) next = new Date(next.getTime() + stepDays * 86400000);
    return next;
  }
  // monthly: keep the day-of-month (clamped to month length)
  const day = new Date(at).getUTCDate();
  while (next < now) {
    const y = next.getUTCFullYear();
    const m = next.getUTCMonth() + 1;
    const last = new Date(Date.UTC(y, m + 1, 0)).getUTCDate();
    next = new Date(Date.UTC(y, m, Math.min(day, last), next.getUTCHours(), next.getUTCMinutes()));
  }
  return next;
}

module.exports = { nextOccurrence };
