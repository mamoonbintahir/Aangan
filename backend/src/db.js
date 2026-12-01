const mongoose = require('mongoose');
const { env } = require('./config/env');
const { logger } = require('./utils/logger');

mongoose.set('strictQuery', true);

async function connectDb(uri = env.mongoUri) {
  await mongoose.connect(uri, {
    serverSelectionTimeoutMS: 15000,
    maxPoolSize: 20,
    autoIndex: true, // indexes are small; keeps deploys simple
  });
  logger.info({ db: mongoose.connection.name }, 'MongoDB connected');
  return mongoose.connection;
}

async function disconnectDb() {
  await mongoose.disconnect();
}

module.exports = { connectDb, disconnectDb };
