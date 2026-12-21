'use strict';

const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

/**
 * JSON-file store with an in-memory cache and atomic writes (tmp + rename).
 *
 * Collections: users, refreshTokens, scores. All access goes through the
 * repository-style methods below, so swapping this file for a Mongo/Postgres
 * implementation later only means re-implementing this same interface
 * (see backend README, "Swapping the storage layer").
 */
class Store {
  constructor(filePath) {
    this.filePath = filePath;
    this.data = { users: [], refreshTokens: [], scores: [] };
    this.load();
  }

  load() {
    fs.mkdirSync(path.dirname(this.filePath), { recursive: true });
    if (!fs.existsSync(this.filePath)) {
      this.save();
      return;
    }
    const raw = fs.readFileSync(this.filePath, 'utf8').trim();
    if (!raw) {
      this.save();
      return;
    }
    const parsed = JSON.parse(raw);
    this.data = {
      users: Array.isArray(parsed.users) ? parsed.users : [],
      refreshTokens: Array.isArray(parsed.refreshTokens) ? parsed.refreshTokens : [],
      scores: Array.isArray(parsed.scores) ? parsed.scores : [],
    };
  }

  save() {
    fs.mkdirSync(path.dirname(this.filePath), { recursive: true });
    const tmp = `${this.filePath}.${process.pid}.${crypto.randomBytes(6).toString('hex')}.tmp`;
    fs.writeFileSync(tmp, JSON.stringify(this.data, null, 2));
    fs.renameSync(tmp, this.filePath); // atomic on the same filesystem
  }

  // ---- users ----
  createUser({ name, age, mobile, email, passwordHash }) {
    const user = {
      id: crypto.randomUUID(),
      name,
      age,
      mobile,
      email,
      passwordHash,
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
    };
    this.data.users.push(user);
    this.save();
    return user;
  }

  findUserById(id) {
    return this.data.users.find((u) => u.id === id) || null;
  }

  findUserByEmail(email) {
    return this.data.users.find((u) => u.email === email) || null;
  }

  findUserByMobile(mobile) {
    return this.data.users.find((u) => u.mobile === mobile) || null;
  }

  updateUser(id, patch) {
    const user = this.findUserById(id);
    if (!user) return null;
    Object.assign(user, patch, { updatedAt: new Date().toISOString() });
    this.save();
    return user;
  }

  // ---- refresh tokens (only SHA-256 hashes are stored) ----
  createRefreshToken({ userId, tokenHash, expiresAt }) {
    const record = {
      id: crypto.randomUUID(),
      userId,
      tokenHash,
      expiresAt,
      revokedAt: null,
      createdAt: new Date().toISOString(),
    };
    this.data.refreshTokens.push(record);
    this.save();
    return record;
  }

  findRefreshTokenByHash(tokenHash) {
    return this.data.refreshTokens.find((t) => t.tokenHash === tokenHash) || null;
  }

  revokeRefreshToken(id) {
    const record = this.data.refreshTokens.find((t) => t.id === id);
    if (record && !record.revokedAt) {
      record.revokedAt = new Date().toISOString();
      this.save();
    }
    return record || null;
  }

  revokeAllRefreshTokensForUser(userId) {
    const now = new Date().toISOString();
    let changed = false;
    for (const record of this.data.refreshTokens) {
      if (record.userId === userId && !record.revokedAt) {
        record.revokedAt = now;
        changed = true;
      }
    }
    if (changed) this.save();
  }

  // ---- scores ----
  createScore({ userId, gameId, score, meta }) {
    const record = {
      id: crypto.randomUUID(),
      userId,
      gameId,
      score,
      meta: meta || null,
      createdAt: new Date().toISOString(),
    };
    this.data.scores.push(record);
    this.save();
    return record;
  }

  scoresForUser(userId) {
    return this.data.scores.filter((s) => s.userId === userId);
  }

  allScores() {
    return [...this.data.scores];
  }
}

function createStore(filePath) {
  return new Store(filePath);
}

module.exports = { Store, createStore };
