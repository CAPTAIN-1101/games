'use strict';

const { isValidGameId } = require('./gameIds');

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const MOBILE_RE = /^[6-9]\d{9}$/;

/**
 * Normalize an Indian mobile number to 10 digits.
 * Accepts an optional +91 / 91 prefix and ignores spaces/hyphens.
 * Returns the 10-digit string, or null when invalid.
 */
function normalizeMobile(value) {
  if (typeof value !== 'string' && typeof value !== 'number') return null;
  let digits = String(value).trim().replace(/[\s-]/g, '');
  if (digits.startsWith('+91')) digits = digits.slice(3);
  else if (digits.startsWith('91') && digits.length === 12) digits = digits.slice(2);
  return MOBILE_RE.test(digits) ? digits : null;
}

function normalizeEmail(value) {
  if (typeof value !== 'string') return null;
  const email = value.trim().toLowerCase();
  return email.length <= 254 && EMAIL_RE.test(email) ? email : null;
}

function toInt(value) {
  if (typeof value === 'number' && Number.isInteger(value)) return value;
  if (typeof value === 'string' && /^-?\d+$/.test(value.trim())) {
    return Number.parseInt(value.trim(), 10);
  }
  return null;
}

function validateName(value, errors) {
  if (typeof value !== 'string' || value.trim().length < 2 || value.trim().length > 60) {
    errors.push('name must be 2-60 characters');
    return undefined;
  }
  return value.trim();
}

function validateAge(value, errors) {
  const age = toInt(value);
  if (age === null || age < 5 || age > 120) {
    errors.push('age must be an integer between 5 and 120');
    return undefined;
  }
  return age;
}

function validatePassword(value, field, errors) {
  if (typeof value !== 'string' || value.length < 8) {
    errors.push(`${field} must be at least 8 characters`);
    return undefined;
  }
  if (value.length > 200) {
    errors.push(`${field} must be at most 200 characters`);
    return undefined;
  }
  return value;
}

/** Each validator returns { value, errors }; value is only used when errors is empty. */
function validateRegister(body = {}) {
  const errors = [];
  const name = validateName(body.name, errors);
  const age = validateAge(body.age, errors);
  const mobile = normalizeMobile(body.mobile);
  if (!mobile) errors.push('mobile must be a 10-digit Indian number starting with 6-9 (optional +91 prefix)');
  const email = normalizeEmail(body.email);
  if (!email) errors.push('email must be a valid email address');
  const password = validatePassword(body.password, 'password', errors);
  return { value: { name, age, mobile, email, password }, errors };
}

function validateLogin(body = {}) {
  const errors = [];
  let identifier = null;
  if (typeof body.identifier === 'string' && body.identifier.trim()) {
    const raw = body.identifier.trim();
    identifier = raw.includes('@') ? normalizeEmail(raw) : normalizeMobile(raw);
  }
  if (!identifier) errors.push('identifier must be a valid email or Indian mobile number');
  if (typeof body.password !== 'string' || !body.password) errors.push('password is required');
  return { value: { identifier, password: body.password }, errors };
}

function validateRefreshToken(body = {}) {
  const errors = [];
  if (typeof body.refreshToken !== 'string' || !body.refreshToken.trim()) {
    errors.push('refreshToken is required');
  }
  return { value: { refreshToken: body.refreshToken }, errors };
}

function validateProfilePatch(body = {}) {
  const errors = [];
  const value = {};
  if (body.name !== undefined) {
    const name = validateName(body.name, errors);
    if (name !== undefined) value.name = name;
  }
  if (body.age !== undefined) {
    const age = validateAge(body.age, errors);
    if (age !== undefined) value.age = age;
  }
  if (body.name === undefined && body.age === undefined) {
    errors.push('provide at least one of: name, age');
  }
  return { value, errors };
}

function validateChangePassword(body = {}) {
  const errors = [];
  if (typeof body.currentPassword !== 'string' || !body.currentPassword) {
    errors.push('currentPassword is required');
  }
  const newPassword = validatePassword(body.newPassword, 'newPassword', errors);
  return { value: { currentPassword: body.currentPassword, newPassword }, errors };
}

function validateScore(body = {}) {
  const errors = [];
  if (!isValidGameId(body.gameId)) errors.push('gameId must be one of the 13 known game ids');
  const score = toInt(body.score);
  if (score === null || score < 0 || score > 10000000) {
    errors.push('score must be an integer between 0 and 10000000');
  }
  let meta;
  if (body.meta !== undefined) {
    if (typeof body.meta !== 'object' || body.meta === null || Array.isArray(body.meta)) {
      errors.push('meta must be an object when provided');
    } else if (JSON.stringify(body.meta).length > 2000) {
      errors.push('meta is too large');
    } else {
      meta = body.meta;
    }
  }
  return { value: { gameId: body.gameId, score, meta }, errors };
}

function parseLimit(value, fallback = 20, max = 100) {
  const n = toInt(value);
  if (n === null) return fallback;
  return Math.min(Math.max(n, 1), max);
}

module.exports = {
  normalizeMobile,
  normalizeEmail,
  validateRegister,
  validateLogin,
  validateRefreshToken,
  validateProfilePatch,
  validateChangePassword,
  validateScore,
  parseLimit,
};
