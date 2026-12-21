'use strict';

const path = require('path');

// backend/ root (src/config -> ../..), so a relative DATA_FILE such as
// ./data/db.json always resolves inside backend/ regardless of the cwd.
const BACKEND_ROOT = path.resolve(__dirname, '..', '..');

function resolveDataFile(value) {
  const raw = value || './data/db.json';
  return path.isAbsolute(raw) ? raw : path.resolve(BACKEND_ROOT, raw);
}

/**
 * Read configuration from process.env at call time (not require time), so
 * tests can set env vars before creating the app. `overrides` win over env.
 */
function getConfig(overrides = {}) {
  const env = process.env;
  const refreshDays = Number.parseInt(env.REFRESH_DAYS, 10);
  const config = {
    port: Number.parseInt(env.PORT, 10) || 4000,
    jwtSecret: env.JWT_SECRET || 'dev-only-change-me',
    jwtExpires: env.JWT_EXPIRES || '1h',
    refreshDays: Number.isFinite(refreshDays) && refreshDays > 0 ? refreshDays : 30,
    corsOrigin: env.CORS_ORIGIN || '*',
    dataFile: resolveDataFile(env.DATA_FILE),
    nodeEnv: env.NODE_ENV || 'development',
  };
  Object.assign(config, overrides);
  if (overrides.dataFile) config.dataFile = resolveDataFile(overrides.dataFile);
  return config;
}

module.exports = { getConfig, BACKEND_ROOT };
