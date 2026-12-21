'use strict';

// The 13 game IDs — must match CONTRACTS.md exactly.
const GAME_IDS = Object.freeze([
  'kursi_dangal',
  'kursi_race',
  'bike_rally',
  'sansad_sprint',
  'vote_catcher',
  'poster_pop',
  'memory_match',
  'rally_snake',
  'wall_tod',
  'helicopter_hawa',
  'sixer_challenge',
  'tug_of_war',
  'janata_quiz',
]);

const GAME_ID_SET = new Set(GAME_IDS);

function isValidGameId(gameId) {
  return typeof gameId === 'string' && GAME_ID_SET.has(gameId);
}

module.exports = { GAME_IDS, isValidGameId };
