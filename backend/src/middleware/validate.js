'use strict';

const { badRequest } = require('./errorHandler');

/**
 * validate(validatorFn) — validatorFn(body) returns { value, errors }.
 * On success the sanitized value is available as req.validated.
 */
function validate(validatorFn) {
  return function validateMiddleware(req, res, next) {
    const { value, errors } = validatorFn(req.body || {});
    if (errors && errors.length) return next(badRequest(errors.join('; ')));
    req.validated = value;
    return next();
  };
}

module.exports = { validate };
