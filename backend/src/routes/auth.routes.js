'use strict';

const express = require('express');
const { validate } = require('../middleware/validate');
const { requireAuth } = require('../middleware/auth');
const {
  validateRegister,
  validateLogin,
  validateRefreshToken,
  validateProfilePatch,
  validateChangePassword,
} = require('../utils/validation');
const { createAuthController } = require('../controllers/auth.controller');

function createAuthRoutes({ store, config, authLimiter }) {
  const router = express.Router();
  const controller = createAuthController({ store, config });
  const auth = requireAuth({ store, config });

  router.post('/register', authLimiter, validate(validateRegister), controller.register);
  router.post('/login', authLimiter, validate(validateLogin), controller.login);
  router.post('/refresh', authLimiter, validate(validateRefreshToken), controller.refresh);
  router.post('/logout', authLimiter, validate(validateRefreshToken), controller.logout);
  router.get('/me', auth, controller.me);
  router.patch('/me', auth, validate(validateProfilePatch), controller.updateMe);
  router.post('/change-password', auth, authLimiter, validate(validateChangePassword), controller.changePassword);

  return router;
}

module.exports = { createAuthRoutes };
