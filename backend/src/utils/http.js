class AppError extends Error {
  constructor(status, code, message, details) {
    super(message || code);
    this.status = status;
    this.code = code;
    this.details = details;
  }
}

const errors = {
  badRequest: (code = 'bad_request', msg = 'Invalid request', details) => new AppError(400, code, msg, details),
  unauthorized: (msg = 'Authentication required') => new AppError(401, 'unauthorized', msg),
  forbidden: (msg = 'Not allowed') => new AppError(403, 'forbidden', msg),
  notFound: (what = 'Resource') => new AppError(404, 'not_found', `${what} not found`),
  conflict: (code = 'conflict', msg = 'Conflict') => new AppError(409, code, msg),
  unavailable: (code = 'service_unavailable', msg = 'Service unavailable') => new AppError(503, code, msg),
};

const ok = (res, data, meta, status = 200) =>
  res.status(status).json(meta ? { success: true, data, meta } : { success: true, data });

const created = (res, data) => ok(res, data, undefined, 201);

/** Wraps async route handlers so rejected promises reach the error handler. */
const ah = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);

/** Page/limit parsing with sane bounds. */
function paging(query, defLimit = 20, maxLimit = 50) {
  const page = Math.max(1, parseInt(query.page, 10) || 1);
  const limit = Math.min(maxLimit, Math.max(1, parseInt(query.limit, 10) || defLimit));
  return { page, limit, skip: (page - 1) * limit };
}

const pageMeta = (page, limit, total) => ({ page, limit, total, hasMore: page * limit < total });

module.exports = { AppError, errors, ok, created, ah, paging, pageMeta };
