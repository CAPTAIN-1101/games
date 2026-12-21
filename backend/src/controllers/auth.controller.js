'use strict';

const bcrypt = require('bcryptjs');
const { signAccessToken, generateRefreshToken, hashToken } = require('../utils/tokens');
const { unauthorized, conflict } = require('../middleware/errorHandler');

// Compared against when the account does not exist, so login timing does
// not reveal whether an email/mobile is registered.
const DUMMY_HASH = bcrypt.hashSync('not-a-real-password', 10);

function publicUser(user) {
  return { id: user.id, name: user.name, age: user.age, mobile: user.mobile, email: user.email };
}

function createAuthController({ store, config }) {
  function issueTokens(user) {
    const accessToken = signAccessToken(config, user);
    const refreshToken = generateRefreshToken();
    const expiresAt = new Date(Date.now() + config.refreshDays * 24 * 60 * 60 * 1000).toISOString();
    store.createRefreshToken({ userId: user.id, tokenHash: hashToken(refreshToken), expiresAt });
    return { user: publicUser(user), accessToken, refreshToken };
  }

  async function register(req, res, next) {
    try {
      const { name, age, mobile, email, password } = req.validated;
      if (store.findUserByEmail(email)) return next(conflict('Email is already registered'));
      if (store.findUserByMobile(mobile)) return next(conflict('Mobile number is already registered'));
      const passwordHash = await bcrypt.hash(password, 10);
      const user = store.createUser({ name, age, mobile, email, passwordHash });
      return res.status(201).json(issueTokens(user));
    } catch (err) {
      return next(err);
    }
  }

  async function login(req, res, next) {
    try {
      const { identifier, password } = req.validated;
      const user = identifier.includes('@')
        ? store.findUserByEmail(identifier)
        : store.findUserByMobile(identifier);
      const ok = await bcrypt.compare(password, user ? user.passwordHash : DUMMY_HASH);
      if (!user || !ok) return next(unauthorized('Invalid credentials'));
      return res.json(issueTokens(user));
    } catch (err) {
      return next(err);
    }
  }

  async function refresh(req, res, next) {
    try {
      const { refreshToken } = req.validated;
      const record = store.findRefreshTokenByHash(hashToken(refreshToken));
      if (!record) return next(unauthorized('Invalid refresh token'));
      if (record.revokedAt) {
        // Reuse of a revoked (already-rotated/logged-out) token: treat as
        // theft and revoke every session for this user.
        store.revokeAllRefreshTokensForUser(record.userId);
        return next(unauthorized('Refresh token reuse detected; all sessions revoked'));
      }
      if (new Date(record.expiresAt).getTime() <= Date.now()) {
        store.revokeRefreshToken(record.id);
        return next(unauthorized('Refresh token expired'));
      }
      const user = store.findUserById(record.userId);
      if (!user) return next(unauthorized('User no longer exists'));
      store.revokeRefreshToken(record.id); // rotation: old token dies here
      return res.json(issueTokens(user));
    } catch (err) {
      return next(err);
    }
  }

  async function logout(req, res, next) {
    try {
      const { refreshToken } = req.validated;
      const record = store.findRefreshTokenByHash(hashToken(refreshToken));
      if (record) store.revokeRefreshToken(record.id);
      return res.json({ ok: true });
    } catch (err) {
      return next(err);
    }
  }

  function me(req, res) {
    return res.json({ user: publicUser(req.user) });
  }

  function updateMe(req, res) {
    const user = store.updateUser(req.user.id, req.validated);
    return res.json({ user: publicUser(user) });
  }

  async function changePassword(req, res, next) {
    try {
      const { currentPassword, newPassword } = req.validated;
      const ok = await bcrypt.compare(currentPassword, req.user.passwordHash);
      if (!ok) return next(unauthorized('Current password is incorrect'));
      const passwordHash = await bcrypt.hash(newPassword, 10);
      store.updateUser(req.user.id, { passwordHash });
      store.revokeAllRefreshTokensForUser(req.user.id);
      return res.json({ ok: true });
    } catch (err) {
      return next(err);
    }
  }

  return { register, login, refresh, logout, me, updateMe, changePassword };
}

module.exports = { createAuthController, publicUser };
