const crypto = require('crypto');
const jwt = require('jsonwebtoken');
const User = require('../models/User');
const { httpError, asyncHandler } = require('../utils/http');

const secret = () => {
  const s = process.env.JWT_SECRET;
  if (!s || s.length < 16) throw new Error('JWT_SECRET must be set in .env (at least 16 characters)');
  return s;
};

const newSessionId = () => crypto.randomUUID();

const signToken = (user, sid) =>
  jwt.sign(
    { sub: String(user._id), role: user.role, ...(sid ? { sid } : {}) },
    secret(),
    { expiresIn: process.env.JWT_EXPIRES_IN || '7d' }
  );

const authenticate = asyncHandler(async (req, res, next) => {
  const [scheme, token] = (req.headers.authorization || '').split(' ');
  if (scheme !== 'Bearer' || !token) throw httpError(401, 'Authentication required');
  let payload;
  try { payload = jwt.verify(token, secret()); } catch { throw httpError(401, 'Invalid or expired token'); }
  // Exclude large profileImage on every request for speed; select activeSessionId to enforce single session
  const user = await User.findById(payload.sub).select('-profileImage +activeSessionId');
  if (!user || user.accountStatus !== 'active') throw httpError(401, 'Account not available');
  if (user.activeSessionId && payload.sid !== user.activeSessionId) {
    throw httpError(
      401,
      'Your account was signed in on another device. Please log in again.',
      { code: 'SESSION_REPLACED' }
    );
  }
  if (!user.activeSessionId && payload.sid) {
    throw httpError(401, 'Your session has ended. Please log in again.', { code: 'SESSION_ENDED' });
  }
  user.activeSessionId = undefined;
  req.user = user;
  next();
});

const requireAdmin = (req, res, next) =>
  req.user && req.user.role === 'admin' ? next() : next(httpError(403, 'Admin access only'));

module.exports = { authenticate, requireAdmin, signToken, secret, newSessionId };
