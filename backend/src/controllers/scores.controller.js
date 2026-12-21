'use strict';

const { isValidGameId } = require('../utils/gameIds');
const { parseLimit } = require('../utils/validation');
const { badRequest } = require('../middleware/errorHandler');

/** Map of userId -> best score, for one game or (gameId=null) per game. */
function bestPerUser(scores, gameId) {
  const bests = new Map();
  for (const s of scores) {
    if (gameId && s.gameId !== gameId) continue;
    const key = gameId ? s.userId : `${s.userId}:${s.gameId}`;
    if (!bests.has(key) || s.score > bests.get(key)) bests.set(key, s.score);
  }
  return bests;
}

function createScoresController({ store }) {
  function nameOf(userId) {
    const user = store.findUserById(userId);
    return user ? user.name : 'Unknown Player';
  }

  function submitScore(req, res) {
    const { gameId, score, meta } = req.validated;
    const previousBest = bestPerUser(store.scoresForUser(req.user.id), gameId).get(req.user.id) || 0;
    const record = store.createScore({ userId: req.user.id, gameId, score, meta });
    const best = Math.max(previousBest, score);
    return res.status(201).json({
      score: { id: record.id, gameId: record.gameId, score: record.score, createdAt: record.createdAt },
      best,
      isBest: score > previousBest,
    });
  }

  function myScores(req, res) {
    const mine = store.scoresForUser(req.user.id);
    const bestMap = bestPerUser(mine, null);
    const bests = {};
    const bestList = [];
    for (const [key, score] of bestMap) {
      const gameId = key.split(':')[1];
      bests[gameId] = score;
      bestList.push({ gameId, score });
    }
    bestList.sort((a, b) => b.score - a.score);
    const recent = [...mine]
      .sort((a, b) => new Date(b.createdAt) - new Date(a.createdAt))
      .slice(0, 20)
      .map((s) => ({ id: s.id, gameId: s.gameId, score: s.score, meta: s.meta, createdAt: s.createdAt }));
    return res.json({ bests, bestList, recent });
  }

  function leaderboardForGame(req, res, next) {
    const { gameId } = req.params;
    if (!isValidGameId(gameId)) return next(badRequest('Unknown gameId'));
    const limit = parseLimit(req.query.limit);
    const rows = [...bestPerUser(store.allScores(), gameId).entries()]
      .map(([userId, score]) => ({ name: nameOf(userId), score, gameId }))
      .sort((a, b) => b.score - a.score)
      .slice(0, limit)
      .map((row, i) => ({ rank: i + 1, ...row }));
    return res.json(rows);
  }

  function overallLeaderboard(req, res) {
    const limit = parseLimit(req.query.limit);
    const totals = new Map(); // userId -> sum of per-game bests
    for (const [key, score] of bestPerUser(store.allScores(), null)) {
      const userId = key.split(':')[0];
      totals.set(userId, (totals.get(userId) || 0) + score);
    }
    const rows = [...totals.entries()]
      .map(([userId, score]) => ({ name: nameOf(userId), score }))
      .sort((a, b) => b.score - a.score)
      .slice(0, limit)
      .map((row, i) => ({ rank: i + 1, ...row }));
    return res.json(rows);
  }

  return { submitScore, myScores, leaderboardForGame, overallLeaderboard };
}

module.exports = { createScoresController };
