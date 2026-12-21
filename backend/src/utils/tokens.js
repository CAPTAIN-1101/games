'use strict';

const crypto = require('crypto');
const jwt = require('jsonwebtoken');

function signAccessToken(config, user) {
  return jwt.sign({ sub: user.id, name: user.name }, config.jwtSecret, {
    expiresIn: config.jwtExpires,
  });
}

function verifyAccessToken(config, token) {
  return jwt.verify(token, config.jwtSecret);
}

/** Opaque refresh token: 48 random bytes as hex. Only its hash is stored. */
function generateRefreshToken() {
  return crypto.randomBytes(48).toString('hex');
}

function hashToken(token) {
  return crypto.createHash('sha256').update(String(token)).digest('hex');
}

module.exports = { signAccessToken, verifyAccessToken, generateRefreshToken, hashToken };
