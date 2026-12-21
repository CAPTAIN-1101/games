'use strict';

const { verifyAccessToken } = require('../utils/tokens');
const { unauthorized } = require('./errorHandler');

/** Bearer-token auth. Attaches the full user record as req.user. */
function requireAuth({ store, config }) {
  return function authMiddleware(req, res, next) {
    const header = req.get('authorization') || '';
    const [scheme, token] = header.split(' ');
    if (scheme !== 'Bearer' || !token) {
      return next(unauthorized('Missing or invalid Authorization header'));
    }
    let payload;
    try {
      payload = verifyAccessToken(config, token);
    } catch {
      return next(unauthorized('Invalid or expired access token'));
    }
    const user = store.findUserById(payload.sub);
    if (!user) return next(unauthorized('User no longer exists'));
    req.user = user;
    return next();
  };
}

module.exports = { requireAuth };
