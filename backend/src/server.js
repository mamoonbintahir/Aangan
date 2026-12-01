const { env, validateEnv } = require('./config/env');
const { logger } = require('./utils/logger');
const { connectDb, disconnectDb } = require('./db');
const { createApp } = require('./app');
const { ensureSeedData } = require('./services/catalog.service');
const { startJobs } = require('./jobs/reminders');

async function main() {
  validateEnv();
  await connectDb();
  await ensureSeedData();
  const app = createApp();
  const server = app.listen(env.port, () => logger.info({ port: env.port, env: env.nodeEnv, auth: env.authMode }, 'Aangan API listening'));
  if (env.enableJobs) startJobs();

  const shutdown = (signal) => {
    logger.info({ signal }, 'Shutting down');
    server.close(async () => {
      await disconnectDb().catch(() => {});
      process.exit(0);
    });
    setTimeout(() => process.exit(1), 10000).unref();
  };
  process.on('SIGTERM', () => shutdown('SIGTERM'));
  process.on('SIGINT', () => shutdown('SIGINT'));
}

main().catch((err) => {
  logger.fatal({ err: err.message }, 'Failed to start');
   
  console.error(err.message);
  process.exit(1);
});
