const { rateLimit, ipKeyGenerator } = require('express-rate-limit');
const mongoose = require('mongoose');
const { z } = require('zod');
const { env } = require('../config/env');
const { AppError, errors } = require('../utils/http');
const { logger } = require('../utils/logger');

/** Validates req[part] against a zod schema and replaces it with the parsed value. */
const validate = (schema, part = 'body') => (req, _res, next) => {
  const result = schema.safeParse(req[part] ?? {});
  if (!result.success) {
    const details = result.error.issues.map((i) => ({ path: i.path.join('.'), message: i.message }));
    return next(errors.badRequest('validation_error', 'Some fields are invalid', details));
  }
  if (part === 'query') req.validQuery = result.data;
  else req[part] = result.data;
  next();
};

/**
 * Partial schema for PATCH bodies with all defaults removed, so updating one
 * field never resets others to their default values.
 */
const patchOf = (schema) =>
  z.object(Object.fromEntries(Object.entries(schema.shape).map(([k, v]) => [k, v instanceof z.ZodDefault ? v.removeDefault() : v])))
    .partial()
    .strict();

/** Rejects malformed ObjectIds in :id style params with 404 rather than 500. */
const validId = (param = 'id') => (req, _res, next) =>
  mongoose.isValidObjectId(req.params[param]) ? next() : next(errors.notFound());

const limiter = (max, windowMs = env.rateLimitWindowMs) =>
  rateLimit({
    windowMs,
    limit: env.isTest ? 10000 : max,
    standardHeaders: 'draft-7',
    legacyHeaders: false,
    keyGenerator: (req) => (req.user ? `u:${req.user._id}` : `ip:${ipKeyGenerator(req.ip || '')}`),
    handler: (_req, res) =>
      res.status(429).json({ success: false, error: { code: 'rate_limited', message: 'Too many requests, slow down.' } }),
  });

const limits = {
  general: limiter(env.rateLimitMax),
  ai: limiter(env.aiRateLimitMax),
  writes: limiter(60),
  reports: limiter(10, 60 * 60 * 1000),
  adminLogin: limiter(10, 15 * 60 * 1000),
};

function notFoundHandler(req, res) {
  res.status(404).json({ success: false, error: { code: 'not_found', message: `No route ${req.method} ${req.path}` } });
}

 
function errorHandler(err, req, res, _next) {
  let e = err;
  if (err instanceof z.ZodError) {
    e = errors.badRequest('validation_error', 'Some fields are invalid',
      err.issues.map((i) => ({ path: i.path.join('.'), message: i.message })));
  }
  else if (err?.name === 'ValidationError') e = errors.badRequest('validation_error', err.message);
  else if (err?.name === 'CastError') e = errors.notFound();
  else if (err?.code === 11000) e = errors.conflict('duplicate', 'Already exists');
  else if (err?.type === 'entity.too.large') e = new AppError(413, 'payload_too_large', 'Request is too large');
  else if (err?.type === 'entity.parse.failed') e = errors.badRequest('invalid_json', 'Malformed JSON');
  else if (err?.name === 'MulterError') e = errors.badRequest('upload_error', err.message);

  if (!(e instanceof AppError)) {
    logger.error({ err: { message: err?.message, stack: err?.stack }, path: req.path }, 'Unhandled error');
    e = new AppError(500, 'internal_error', 'Something went wrong');
  }
  const body = { success: false, error: { code: e.code, message: e.message } };
  if (e.details) body.error.details = e.details;
  res.status(e.status).json(body);
}

module.exports = { validate, patchOf, validId, limits, notFoundHandler, errorHandler };
