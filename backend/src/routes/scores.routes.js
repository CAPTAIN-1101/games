'use strict';

const express = require('express');
const { validate } = require('../middleware/validate');
const { requireAuth } = require('../middleware/auth');
const { validateScore } = require('../utils/validation');
const { createScoresController } = require('../controllers/scores.controller');

function createScoresRoutes({ store, config }) {
  const router = express.Router();
  const controller = createScoresController({ store });
  const auth = requireAuth({ store, config });

  router.post('/scores', auth, validate(validateScore), controller.submitScore);
  router.get('/scores/me', auth, controller.myScores);
  router.get('/leaderboard', controller.overallLeaderboard);
  router.get('/leaderboard/:gameId', controller.leaderboardForGame);

  return router;
}

module.exports = { createScoresRoutes };
