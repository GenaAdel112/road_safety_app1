const crypto = require('crypto');
const router = require('express').Router();
const { User, Post, Reaction, HazardReport, Hazard, ResolutionRequest, DetectionSession, Detection } = require('../models');
const { authenticate, requireAdmin, signToken, newSessionId } = require('../middleware/auth');
const { createRateLimiter } = require('../middleware/security');
const { asyncHandler, httpError, pick, requireString } = require('../utils/http');
const cache = require('../utils/cache');
const V = require('../utils/validators');
const { sendOtpEmail } = require('../services/email.service');
const { verifySocialCredentials } = require('../services/socialAuth.service');

const authLimiter = createRateLimiter({ windowMs: 60_000, max: 20, message: 'Too many login attempts. Please wait a minute.' });
const otpLimiter = createRateLimiter({ windowMs: 60_000, max: 8, message: 'Too many OTP requests. Please wait a minute.' });

const sha256 = (value) => crypto.createHash('sha256').update(String(value)).digest('hex');

const maskEmail = (email) => {
  const [local, domain] = String(email || '').split('@');
  if (!local || !domain) return email;
  const visible = local.length <= 2 ? local[0] : local.slice(0, 2);
  return `${visible}***@${domain}`;
};

const findUserByIdentifier = async (raw, selectExtra = '') => {
  const identifier = String(raw || '').trim();
  const lower = identifier.toLowerCase();
  const normalizedPhone = V.normalizePhone(identifier);
  const query = identifier.includes('@')
    ? { email: lower }
    : { $or: [{ email: lower }, { username: lower }, { phoneNumber: normalizedPhone }] };
  const q = User.findOne(query);
  if (selectExtra) q.select(selectExtra);
  return q;
};

const serializeAuthUser = (user) => {
  const obj = typeof user.toJSON === 'function' ? user.toJSON() : { ...user };
  const hasPassword = Boolean(user.password);
  delete obj.password;
  delete obj.activeSessionId;
  return { ...obj, hasPassword };
};

// POST /api/auth/register  -> role is ALWAYS "user" (admins are promoted from the server side)
router.post('/register', authLimiter, asyncHandler(async (req, res) => {
  const data = pick(req.body, [
    'username', 'password', 'email', 'phoneNumber', 'fullName', 'dateOfBirth', 'profileImage', 'city',
  ]);
  for (const k of ['username', 'password', 'email', 'phoneNumber', 'fullName', 'city']) {
    if (data[k] !== undefined && typeof data[k] !== 'string') throw httpError(400, `${k} must be a string`);
  }
  if (data.email) {
    const existing = await User.findOne({ email: data.email.toLowerCase().trim() }).select('+password');
    if (existing && !existing.password) {
      const provider = existing.authProvider && existing.authProvider !== 'local'
        ? existing.authProvider
        : (existing.socialIds?.google ? 'google' : existing.socialIds?.facebook ? 'facebook' : 'google');
      const label = provider.charAt(0).toUpperCase() + provider.slice(1);
      throw httpError(
        409,
        `This email is already linked with ${label}. Please continue with ${label} sign-in to access the same account.`,
        { code: 'SOCIAL_AUTH_REQUIRED', fields: { provider } }
      );
    }
  }
  const sid = newSessionId();
  const user = await User.create({
    ...data,
    role: 'user',
    activeSessionId: sid,
    lastLogin: new Date(),
  });
  res.status(201).json({ token: signToken(user, sid), user: serializeAuthUser(user) });
}));

// POST /api/auth/login  (accepts email OR identifier: email / phone / username)
// Enforces single active session: logging in generates a new sessionId, forcing any older session out.
router.post('/login', authLimiter, asyncHandler(async (req, res) => {
  const raw = req.body.identifier ?? req.body.email;
  const identifier = requireString(raw, 'email').trim();
  const password = requireString(req.body.password, 'password');

  const user = await findUserByIdentifier(identifier, '+password +activeSessionId');
  if (!user) throw httpError(404, 'This email or account is not registered. Please sign up first.');
  if (!user.password) {
    const provider = user.authProvider && user.authProvider !== 'local'
      ? user.authProvider
      : (user.socialIds?.google ? 'google' : user.socialIds?.facebook ? 'facebook' : 'google');
    const label = provider.charAt(0).toUpperCase() + provider.slice(1);
    throw httpError(
      409,
      `This account is linked with ${label}. Continuing with ${label} sign-in to open your account.`,
      { code: 'SOCIAL_AUTH_REQUIRED', fields: { provider } }
    );
  }
  if (!(await user.comparePassword(password))) throw httpError(401, 'Incorrect password.');
  if (user.accountStatus !== 'active') throw httpError(403, `Account is ${user.accountStatus}`);

  const sid = newSessionId();
  await User.updateOne({ _id: user._id }, { lastLogin: new Date(), activeSessionId: sid });
  res.json({ token: signToken(user, sid), user: serializeAuthUser(user) });
}));

// POST /api/auth/logout -> invalidates current session token on the server
router.post('/logout', authenticate, asyncHandler(async (req, res) => {
  const fcmToken = typeof req.body?.fcmToken === 'string' ? req.body.fcmToken.trim() : '';
  const update = { $set: { activeSessionId: null } };
  if (fcmToken) update.$pull = { deviceTokens: fcmToken };
  await User.updateOne({ _id: req.user._id }, update);
  res.json({ loggedOut: true });
}));

// GET /api/auth/social/accounts?provider=google|facebook
// Omits heavy base64 profileImage by default for fast responses; pass ?includeImages=true if needed.
router.get('/social/accounts', asyncHandler(async (req, res) => {
  const provider = String(req.query.provider || '').toLowerCase();
  const includeImages = req.query.includeImages === 'true';
  const filter = provider === 'google' || provider === 'facebook'
    ? { $or: [{ authProvider: provider }, { [`socialIds.${provider}`]: { $exists: true, $ne: null } }] }
    : {};
  const projection = includeImages
    ? 'fullName email username profileImage authProvider'
    : 'fullName email username authProvider';
  const users = await User.find(filter)
    .select(projection)
    .sort({ lastLogin: -1, registrationDate: -1 })
    .limit(5)
    .lean();
  res.json({ accounts: users });
}));

// POST /api/auth/social  { provider: "google"|"facebook", email?, fullName?, providerId?, idToken?, accessToken? }
// Uses direct profile payload when OAuth tokens are not supplied (dev/no Cloud Console setup),
// or verifies tokens against Google/Facebook when provided.
router.post('/social', asyncHandler(async (req, res) => {
  const provider = requireString(req.body.provider, 'provider').toLowerCase().trim();
  if (provider !== 'google' && provider !== 'facebook') {
    throw httpError(400, 'provider must be google or facebook');
  }
  const idToken = typeof req.body.idToken === 'string' ? req.body.idToken.trim() : '';
  const accessToken = typeof req.body.accessToken === 'string' ? req.body.accessToken.trim() : '';

  let email;
  let fullName;
  let providerId;
  let picture;
  let emailVerified = false;

  if (idToken || accessToken) {
    try {
      const verified = await verifySocialCredentials({ provider, idToken, accessToken });
      email = verified.email;
      fullName = verified.fullName;
      providerId = verified.providerId || `${provider}_${email}`;
      picture = verified.picture;
      emailVerified = true;
    } catch (err) {
      const fallbackEmail = typeof req.body.email === 'string' ? req.body.email.toLowerCase().trim() : '';
      const fallbackName = typeof req.body.fullName === 'string' ? req.body.fullName.trim() : '';
      if (!fallbackEmail || !fallbackName) throw err;
      email = fallbackEmail;
      fullName = fallbackName;
      providerId = typeof req.body.providerId === 'string' && req.body.providerId.trim()
        ? req.body.providerId.trim()
        : `${provider}_${email}`;
    }
  } else {
    email = requireString(req.body.email, 'email').toLowerCase().trim();
    fullName = requireString(req.body.fullName, 'fullName').trim();
    providerId = typeof req.body.providerId === 'string' && req.body.providerId.trim()
      ? req.body.providerId.trim()
      : `${provider}_${email}`;
  }

  let user = await User.findOne({
    $or: [{ email }, { [`socialIds.${provider}`]: providerId }],
  }).select('+password');
  let isNewUser = false;
  const sid = newSessionId();

  if (user) {
    if (user.accountStatus !== 'active') throw httpError(403, `Account is ${user.accountStatus}`);
    user.socialIds = { ...(user.socialIds || {}), [provider]: providerId };
    if (emailVerified) user.emailVerified = true;
    user.activeSessionId = sid;
    user.lastLogin = new Date();
    if (!user.profileImage && picture) user.profileImage = picture;
    await user.save();
  } else {
    isNewUser = true;
    const base = email.split('@')[0].toLowerCase().replace(/[^a-z0-9_.]/g, '');
    const suffix = Math.floor(1000 + Math.random() * 9000);
    const username = `${base.length >= 3 ? base.slice(0, 20) : 'rs_user'}_${suffix}`;
    user = await User.create({
      username,
      email,
      fullName,
      profileImage: picture,
      authProvider: provider,
      socialIds: { [provider]: providerId },
      emailVerified,
      activeSessionId: sid,
      city: 'Aswan',
      role: 'user',
      lastLogin: new Date(),
    });
  }

  res.status(isNewUser ? 201 : 200).json({
    token: signToken(user, sid),
    user: serializeAuthUser(user),
    isNewUser,
  });
}));

router.get('/me', authenticate, asyncHandler(async (req, res) => {
  const user = await User.findById(req.user._id).select('+password').lean();
  res.json({ user: user ? serializeAuthUser(user) : req.user });
}));

// DELETE /api/auth/me  (Delete account permanently from MongoDB)
router.delete('/me', authenticate, asyncHandler(async (req, res) => {
  const uid = req.user._id;
  const userPostIds = await Post.distinct('_id', { user: uid });
  await Promise.all([
    Reaction.deleteMany({ $or: [{ user: uid }, { post: { $in: userPostIds } }] }),
    Post.deleteMany({ user: uid }),
    HazardReport.deleteMany({ user: uid }),
    User.deleteOne({ _id: uid }),
  ]);
  res.json({ deleted: true });
}));

// PATCH /api/auth/me  (Edit Profile / Edit Photo)
router.patch('/me', authenticate, asyncHandler(async (req, res) => {
  const allowed = pick(req.body, ['fullName', 'email', 'phoneNumber', 'city', 'profileImage', 'password']);
  const user = await User.findById(req.user._id).select('+password');
  if (!user) throw httpError(404, 'User not found');

  if (allowed.profileImage === null) {
    user.profileImage = undefined;
    delete allowed.profileImage;
  }
  Object.entries(allowed).forEach(([k, v]) => {
    if (k === 'password' && (!v || typeof v !== 'string' || !v.trim())) return;
    user[k] = v;
  });
  await user.save();
  res.json({ user: serializeAuthUser(user) });
}));

// PATCH /api/auth/me/settings  (Settings toggles)
router.patch('/me/settings', authenticate, asyncHandler(async (req, res) => {
  const allowedKeys = [
    'nearbyHazardAlerts', 'visionDetection', 'motionVerification',
    'lowDataMode', 'anonymizeHazardReports', 'showVerifiedBadge', 'locationHistory',
  ];
  const updates = {};
  for (const key of allowedKeys) {
    if (typeof req.body[key] === 'boolean') updates[`settings.${key}`] = req.body[key];
  }
  const user = await User.findByIdAndUpdate(
    req.user._id,
    { $set: updates },
    { returnDocument: 'after', runValidators: true }
  ).select('-profileImage');
  res.json({ user, settings: user.settings });
}));

// POST /api/auth/me/fcm-token  { token }  (register device token for FCM push)
router.post('/me/fcm-token', authenticate, asyncHandler(async (req, res) => {
  const token = requireString(req.body.token, 'token').trim();
  await User.updateOne({ _id: req.user._id }, { $addToSet: { deviceTokens: token } });
  res.json({ registered: true });
}));

// DELETE /api/auth/me/fcm-token  { token }
router.delete('/me/fcm-token', authenticate, asyncHandler(async (req, res) => {
  const token = requireString(req.body?.token || req.query?.token, 'token').trim();
  await User.updateOne({ _id: req.user._id }, { $pull: { deviceTokens: token } });
  res.json({ removed: true });
}));

// POST /api/auth/change-password  { oldPassword?, newPassword }  (authenticated)
router.post('/change-password', authenticate, asyncHandler(async (req, res) => {
  const newPassword = requireString(req.body.newPassword, 'newPassword');
  const user = await User.findById(req.user._id).select('+password');
  if (!user) throw httpError(404, 'User not found');
  if (user.password) {
    const oldPassword = requireString(req.body.oldPassword, 'oldPassword');
    if (!(await user.comparePassword(oldPassword))) {
      throw httpError(401, 'Old password is incorrect.');
    }
  }
  user.password = newPassword;
  await user.save();
  res.json({ updated: true, hasPassword: true });
}));

// POST /api/auth/forgot-password/request-otp  { identifier }  (accepts email or phone, sends free email OTP)
router.post('/forgot-password/request-otp', otpLimiter, asyncHandler(async (req, res) => {
  const raw = req.body.identifier ?? req.body.email ?? req.body.phoneNumber;
  const identifier = requireString(raw, 'identifier').trim();

  const user = await findUserByIdentifier(identifier, '+resetOtpSentAt');
  if (!user) {
    throw httpError(404, 'No account found matching this email or phone number.');
  }
  if (!user.email || user.email.endsWith('.local')) {
    throw httpError(400, 'No valid email address is linked to this account.');
  }
  if (user.resetOtpSentAt && Date.now() - user.resetOtpSentAt.getTime() < 45 * 1000) {
    const waitSec = Math.ceil((45 * 1000 - (Date.now() - user.resetOtpSentAt.getTime())) / 1000);
    throw httpError(429, `Please wait ${waitSec}s before requesting a new code.`);
  }

  const otp = String(crypto.randomInt(100000, 1000000));
  const otpHash = sha256(otp);
  const expiresAt = new Date(Date.now() + 15 * 60 * 1000);

  await sendOtpEmail({
    to: user.email,
    fullName: user.fullName,
    otp,
    expiresMinutes: 15,
  });

  await User.updateOne(
    { _id: user._id },
    {
      $set: {
        resetOtpHash: otpHash,
        resetOtpExpiresAt: expiresAt,
        resetOtpAttempts: 0,
        resetOtpSentAt: new Date(),
        resetTokenHash: null,
        resetTokenExpiresAt: null,
      },
    }
  );

  res.json({
    sent: true,
    maskedEmail: maskEmail(user.email),
    expiresInMinutes: 15,
  });
}));

// POST /api/auth/forgot-password/verify-otp  { identifier, otp }
router.post('/forgot-password/verify-otp', otpLimiter, asyncHandler(async (req, res) => {
  const raw = req.body.identifier ?? req.body.email ?? req.body.phoneNumber;
  const identifier = requireString(raw, 'identifier').trim();
  const otp = requireString(req.body.otp, 'otp').trim();

  if (!/^\d{6}$/.test(otp)) {
    throw httpError(400, 'Please enter the 6-digit verification code.');
  }

  const user = await findUserByIdentifier(
    identifier,
    '+resetOtpHash +resetOtpExpiresAt +resetOtpAttempts'
  );
  if (!user || !user.resetOtpHash || !user.resetOtpExpiresAt) {
    throw httpError(400, 'No active verification code found. Please request a new code.');
  }
  if (user.resetOtpExpiresAt < new Date()) {
    throw httpError(400, 'Verification code has expired. Please request a new code.');
  }
  if ((user.resetOtpAttempts || 0) >= 5) {
    throw httpError(429, 'Too many failed attempts. Please request a new code.');
  }

  if (sha256(otp) !== user.resetOtpHash) {
    const nextAttempts = (user.resetOtpAttempts || 0) + 1;
    await User.updateOne({ _id: user._id }, { $set: { resetOtpAttempts: nextAttempts } });
    const remaining = Math.max(0, 5 - nextAttempts);
    throw httpError(
      400,
      remaining > 0
        ? `Invalid verification code. ${remaining} attempt(s) remaining.`
        : 'Invalid verification code. Please request a new code.'
    );
  }

  const resetToken = crypto.randomBytes(24).toString('hex');
  await User.updateOne(
    { _id: user._id },
    {
      $set: {
        resetOtpHash: null,
        resetOtpExpiresAt: null,
        resetOtpAttempts: 0,
        resetTokenHash: sha256(resetToken),
        resetTokenExpiresAt: new Date(Date.now() + 15 * 60 * 1000),
      },
    }
  );

  res.json({
    verified: true,
    resetToken,
    fullName: user.fullName,
  });
}));

// POST /api/auth/forgot-password/reset  { identifier, resetToken, newPassword }
router.post('/forgot-password/reset', otpLimiter, asyncHandler(async (req, res) => {
  const raw = req.body.identifier ?? req.body.email ?? req.body.phoneNumber;
  const identifier = requireString(raw, 'identifier').trim();
  const resetToken = requireString(req.body.resetToken, 'resetToken').trim();
  const newPassword = requireString(req.body.newPassword, 'newPassword');

  const user = await findUserByIdentifier(
    identifier,
    '+password +resetTokenHash +resetTokenExpiresAt'
  );
  if (!user || !user.resetTokenHash || !user.resetTokenExpiresAt) {
    throw httpError(400, 'Password reset session is invalid or expired. Please verify OTP again.');
  }
  if (user.resetTokenExpiresAt < new Date() || sha256(resetToken) !== user.resetTokenHash) {
    throw httpError(401, 'Password reset verification expired. Please request a new OTP code.');
  }

  user.password = newPassword;
  user.resetTokenHash = null;
  user.resetTokenExpiresAt = null;
  user.activeSessionId = null;
  await user.save();
  res.json({ reset: true });
}));

// GET /api/auth/me/stats  (Profile & Dashboard stats computed from MongoDB)
router.get('/me/stats', authenticate, asyncHandler(async (req, res) => {
  const monthStart = new Date();
  monthStart.setDate(1);
  monthStart.setHours(0, 0, 0, 0);

  const [userPostIds, userSessionIds] = await Promise.all([
    Post.distinct('_id', { user: req.user._id }),
    DetectionSession.distinct('_id', { user: req.user._id }),
  ]);

  const [postsCount, likesCount, approvedCount, monthlyReports, monthlyDetections] = await Promise.all([
    Post.countDocuments({ user: req.user._id }),
    Reaction.countDocuments({ post: { $in: userPostIds }, reactionType: 'like' }),
    Reaction.countDocuments({ post: { $in: userPostIds }, reactionType: 'helpful' }),
    HazardReport.countDocuments({
      user: req.user._id,
      reportStatus: { $in: ['approved', 'pending'] },
      createdAt: { $gte: monthStart },
    }),
    Detection.countDocuments({
      session: { $in: userSessionIds },
      status: 'confirmed',
      detectedAt: { $gte: monthStart },
    }),
  ]);

  const monthlyVerified = monthlyReports + monthlyDetections;
  res.json({
    reputationScore: req.user.reputationScore || 0,
    postsCount,
    likesCount,
    approvedCount,
    monthlyVerified,
    monthlyProgress: Math.min(1, monthlyVerified / 15),
  });
}));

// GET /api/auth/admin/overview  (Single-roundtrip cached summary for Admin Dashboard)
router.get('/admin/overview', authenticate, requireAdmin, asyncHandler(async (req, res) => {
  const cacheKey = 'admin:overview';
  const cached = cache.get(cacheKey);
  if (cached) return res.json({ counts: cached });

  const [
    totalUsers,
    pendingPosts,
    pendingReports,
    pendingResolutions,
    pendingHazards,
    activeHazards,
    resolvedHazards,
  ] = await Promise.all([
    User.countDocuments({}),
    Post.countDocuments({ status: 'pending' }),
    HazardReport.countDocuments({ reportStatus: 'pending' }),
    ResolutionRequest.countDocuments({ status: 'pending' }),
    Hazard.countDocuments({ hazardStatus: 'pending' }),
    Hazard.countDocuments({ hazardStatus: 'active' }),
    Hazard.countDocuments({ hazardStatus: 'resolved' }),
  ]);

  const counts = {
    totalUsers,
    pendingPosts,
    pendingReports,
    pendingResolutions,
    pendingHazards,
    activeHazards,
    resolvedHazards,
  };
  cache.set(cacheKey, counts, 15_000);
  res.json({ counts });
}));

module.exports = router;
