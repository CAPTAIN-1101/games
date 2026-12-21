'use strict';

class ApiError extends Error {
  constructor(status, code, message) {
    super(message);
    this.status = status;
    this.code = code;
  }
}

function badRequest(message) {
  return new ApiError(400, 'VALIDATION_ERROR', message);
}
function unauthorized(message = 'Unauthorized') {
  return new ApiError(401, 'UNAUTHORIZED', message);
}
function conflict(message) {
  return new ApiError(409, 'CONFLICT', message);
}
function notFound(message = 'Not found') {
  return new ApiError(404, 'NOT_FOUND', message);
}

// eslint-disable-next-line no-unused-vars
function errorHandler(err, req, res, next) {
  if (err instanceof ApiError) {
    return res.status(err.status).json({ error: { code: err.code, message: err.message } });
  }
  // Malformed JSON body from express.json()
  if (err && err.type === 'entity.parse.failed') {
    return res.status(400).json({ error: { code: 'VALIDATION_ERROR', message: 'Invalid JSON body' } });
  }
  if (err && err.type === 'entity.too.large') {
    return res.status(413).json({ error: { code: 'PAYLOAD_TOO_LARGE', message: 'Request body too large' } });
  }
  // Never leak stacks or internals to clients.
  console.error(err);
  return res.status(500).json({ error: { code: 'INTERNAL_ERROR', message: 'Internal server error' } });
}

function notFoundHandler(req, res) {
  return res.status(404).json({ error: { code: 'NOT_FOUND', message: 'Not found' } });
}

module.exports = { ApiError, badRequest, unauthorized, conflict, notFound, errorHandler, notFoundHandler };
