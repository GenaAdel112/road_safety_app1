const mongoose = require('mongoose');
const C = require('../config/constants');

const httpError = (status, message, extra = {}) => Object.assign(new Error(message), { status, ...extra });
const asyncHandler = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);

// whitelist fields from req.body (prevents mass-assignment, e.g. role / status)
const pick = (obj, keys) =>
  Object.fromEntries(keys.filter((k) => obj && obj[k] !== undefined).map((k) => [k, obj[k]]));

const parsePage = (q) => {
  const limit = Math.min(Math.max(parseInt(q.limit, 10) || C.PAGE.defaultLimit, 1), C.PAGE.maxLimit);
  const page = Math.max(parseInt(q.page, 10) || 1, 1);
  return { page, limit, skip: (page - 1) * limit };
};

// body/query values must be plain strings (blocks NoSQL operator injection like {"$gt": ""})
const requireString = (value, name) => {
  if (typeof value !== 'string' || !value) throw httpError(400, `${name} is required`, { fields: { [name]: 'Required' } });
  return value;
};
const oneOf = (value, list, name) => {
  if (!list.includes(value)) throw httpError(400, `${name} must be one of: ${list.join(', ')}`, { fields: { [name]: 'Invalid value' } });
  return value;
};
const requireId = (id) => {
  if (!mongoose.isValidObjectId(id)) throw httpError(400, 'Invalid id');
  return id;
};

module.exports = { httpError, asyncHandler, pick, parsePage, requireString, oneOf, requireId };
