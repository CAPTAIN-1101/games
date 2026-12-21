'use strict';

require('dotenv').config();

const { createApp } = require('./app');
const { getConfig } = require('./config/env');

const config = getConfig();
if (config.jwtSecret === 'dev-only-change-me' || config.jwtSecret.startsWith('change-me')) {
  console.warn('[neta-khel-api] WARNING: JWT_SECRET is not set to a real secret. Set it in .env before production.');
}

const app = createApp();
app.listen(config.port, () => {
  console.log(`[neta-khel-api] listening on http://localhost:${config.port}`);
  console.log(`[neta-khel-api] health: http://localhost:${config.port}/api/health`);
});
