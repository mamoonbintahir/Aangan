const express = require('express');
const path = require('path');
const fs = require('fs');
const helmet = require('helmet');
const cors = require('cors');
const compression = require('compression');
const pinoHttp = require('pino-http');
const mongoose = require('mongoose');
const swaggerUi = require('swagger-ui-express');
const YAML = require('yaml');
const { env } = require('./config/env');
const { logger } = require('./utils/logger');
const { limits, notFoundHandler, errorHandler } = require('./middleware/common');
const { usingCloudinary } = require('./integrations/storage');
const { isAiConfigured } = require('./integrations/llm');
const { getFirebase } = require('./integrations/firebase');

function createApp() {
  const app = express();
  app.disable('x-powered-by');
  app.set('trust proxy', 1); // behind Render/Railway load balancer

  app.use(helmet({ crossOriginResourcePolicy: { policy: 'cross-origin' } }));
  app.use(cors({
    origin: env.corsOrigins.length ? env.corsOrigins : env.isProd ? false : true,
    methods: ['GET', 'POST', 'PATCH', 'PUT', 'DELETE'],
  }));
  app.use(compression());
  app.use(express.json({ limit: '200kb' }));
  if (!env.isTest) {
    app.use(pinoHttp({
      logger,
      autoLogging: { ignore: (req) => req.url === '/health' },
      serializers: { req: (r) => ({ method: r.method, url: r.url.split('?')[0] }), res: (r) => ({ statusCode: r.statusCode }) },
    }));
  }

  // Health check for the host / uptime monitor.
  app.get('/health', (_req, res) => {
    const db = mongoose.connection.readyState === 1;
    res.status(db ? 200 : 503).json({
      status: db ? 'ok' : 'degraded',
      db,
      services: { ai: isAiConfigured(), firebase: Boolean(getFirebase()), cloudinary: usingCloudinary() },
      version: require('../package.json').version,
    });
  });

  // Public legal pages required by Google Play (privacy policy, terms,
  // account deletion instructions).
  const publicDir = path.join(__dirname, '..', 'public');
  const legal = { '/privacy': 'privacy.html', '/terms': 'terms.html', '/account-deletion': 'account-deletion.html' };
  for (const [route, file] of Object.entries(legal)) {
    const html = fs.readFileSync(path.join(publicDir, file), 'utf8').replaceAll('{{SUPPORT_EMAIL}}', env.supportEmail);
    app.get(route, (_req, res) => res.type('html').set('Cache-Control', 'public, max-age=3600').send(html));
  }
  app.get('/legal.css', (_req, res) => res.sendFile(path.join(publicDir, 'legal.css')));

  // API docs
  const specPath = path.join(__dirname, '..', 'docs', 'openapi.yaml');
  if (fs.existsSync(specPath)) {
    const spec = YAML.parse(fs.readFileSync(specPath, 'utf8'));
    app.get('/api/v1/openapi.json', (_req, res) => res.json(spec));
    app.use('/docs', swaggerUi.serve, swaggerUi.setup(spec, { customSiteTitle: 'Aangan API' }));
  }

  // Scheduled work for free hosting: an external free scheduler (cron-job.org)
  // calls this URL. It also keeps a sleeping free instance awake.
  app.post('/internal/cron/:task', async (req, res, next) => {
    try {
      if (!env.cronSecret || req.get('x-cron-secret') !== env.cronSecret) return res.status(404).end();
      const result = {};
      if (req.params.task === 'daily') result.weatherAlerts = await require('./jobs/weatherAlerts').sendWeatherAlerts();
      else if (req.params.task === 'minute') result.reminders = env.reminderPush ? await require('./jobs/reminders').dispatchDueReminders() : 0;
      else return res.status(404).end();
      res.json({ ok: true, ...result });
    } catch (err) {
      next(err);
    }
  });

  // Locally stored uploads (only used when Cloudinary is not configured).
  if (!usingCloudinary()) {
    app.use('/uploads', express.static(path.resolve(env.uploadDir), { maxAge: '7d', index: false }));
  }

  const api = express.Router();
  api.use(limits.general);
  api.use(require('./routes/admin.routes'));
  api.use(require('./routes/misc.routes')); // includes public /catalog
  api.use(require('./routes/me.routes'));
  api.use(require('./routes/listings.routes'));
  api.use(require('./routes/animals.routes'));
  api.use(require('./routes/ai.routes'));
  api.use(require('./routes/feed.routes'));
  app.use('/api/v1', api);

  app.use(notFoundHandler);
  app.use(errorHandler);
  return app;
}

module.exports = { createApp };
