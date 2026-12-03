const pino = require('pino');
const { env } = require('../config/env');

// Never log secrets, tokens, OTPs, full phone numbers or conversation text.
const logger = pino({
  level: env.isTest ? 'silent' : process.env.LOG_LEVEL || 'info',
  redact: {
    paths: [
      'req.headers.authorization',
      'req.headers.cookie',
      '*.token',
      '*.idToken',
      '*.password',
      '*.otp',
      '*.phone',
      '*.text',
      '*.messages',
    ],
    censor: '[redacted]',
  },
});

/** "+923001234567" → "+92300****567" for logs. */
const maskPhone = (p) => (p && p.length > 7 ? `${p.slice(0, 6)}****${p.slice(-3)}` : '***');

module.exports = { logger, maskPhone };
