'use strict';

require('dotenv').config();

const bcrypt = require('bcryptjs');
const { getConfig } = require('./config/env');
const { createStore } = require('./models/store');

/**
 * Seed a demo account + a few demo scores (idempotent).
 * WARNING: demo credentials are public knowledge — remove/disable this
 * account before any production deployment.
 */
async function seed() {
  const config = getConfig();
  const store = createStore(config.dataFile);

  let user = store.findUserByEmail('demo@netakhel.local');
  if (!user) {
    const passwordHash = await bcrypt.hash('Demo@1234', 10);
    user = store.createUser({
      name: 'Demo Player',
      age: 25,
      mobile: '9876543210',
      email: 'demo@netakhel.local',
      passwordHash,
    });
    console.log('[seed] created demo user demo@netakhel.local / Demo@1234');
  } else {
    console.log('[seed] demo user already exists, skipping creation');
  }

  if (store.scoresForUser(user.id).length === 0) {
    const demoScores = [
      { gameId: 'kursi_dangal', score: 1250 },
      { gameId: 'vote_catcher', score: 860 },
      { gameId: 'janata_quiz', score: 700 },
      { gameId: 'poster_pop', score: 432 },
    ];
    for (const s of demoScores) store.createScore({ userId: user.id, ...s });
    console.log(`[seed] added ${demoScores.length} demo scores`);
  } else {
    console.log('[seed] demo scores already exist, skipping');
  }

  console.log('[seed] WARNING: remove the demo account before production use.');
}

if (require.main === module) {
  seed().catch((err) => {
    console.error('[seed] failed:', err);
    process.exit(1);
  });
}

module.exports = { seed };
