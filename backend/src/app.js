'use strict';

const express = require('express');
const cors = require('cors');
const { getConfig } = require('./config/env');
const { createStore } = require('./models/store');
const { rateLimit } = require('./middleware/rateLimit');
const { errorHandler, notFoundHandler } = require('./middleware/errorHandler');
const { createAuthRoutes } = require('./routes/auth.routes');
const { createScoresRoutes } = require('./routes/scores.routes');

function securityHeaders(req, res, next) {
  res.set('X-Content-Type-Options', 'nosniff');
  res.set('X-Frame-Options', 'DENY');
  res.set('Referrer-Policy', 'no-referrer');
  res.set('X-XSS-Protection', '0');
  res.set('Cross-Origin-Resource-Policy', 'same-site');
  res.set('Content-Security-Policy', "default-src 'none'; frame-ancestors 'none'");
  res.removeHeader('X-Powered-By');
  next();
}

function corsOptions(config) {
  if (!config.corsOrigin || config.corsOrigin.trim() === '*') return { origin: '*' };
  const allowed = config.corsOrigin.split(',').map((o) => o.trim()).filter(Boolean);
  return {
    origin(origin, callback) {
      if (!origin || allowed.includes(origin)) return callback(null, true);
      return callback(new Error('Origin not allowed by CORS'));
    },
  };
}

/**
 * Build the Express app. Config is read from process.env at create time,
 * so tests can point DATA_FILE at a temp file before calling createApp().
 * `overrides` may set any config field (e.g. { dataFile, jwtSecret }).
 */
function createApp(overrides = {}) {
  const config = getConfig(overrides);
  const store = createStore(config.dataFile);

  const app = express();
  app.disable('x-powered-by');
  app.set('trust proxy', 1);

  app.use(securityHeaders);
  app.use(cors(corsOptions(config)));
  app.use(express.json({ limit: '100kb' }));

  const generalLimiter = rateLimit({ windowMs: 15 * 60 * 1000, max: 300 });
  const authLimiter = rateLimit({ windowMs: 15 * 60 * 1000, max: 20 });
  app.use('/api', generalLimiter);

  app.get('/api/health', (req, res) => {
    res.json({ ok: true, service: 'neta-khel-api', time: new Date().toISOString() });
  });

  app.use('/api/auth', createAuthRoutes({ store, config, authLimiter }));
  app.use('/api', createScoresRoutes({ store, config }));

  app.use(notFoundHandler);
  app.use(errorHandler);

  app.locals.config = config;
  app.locals.store = store;
  return app;
}

module.exports = { createApp };
