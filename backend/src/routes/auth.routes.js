const router = require('express').Router();
const { User, Post, Reaction, HazardReport } = require('../models');
const { authenticate, signToken } = require('../middleware/auth');
const { asyncHandler, httpError, pick, requireString } = require('../utils/http');
const V = require('../utils/validators');

// POST /api/auth/register  -> role is ALWAYS "user" (admins are promoted from the server side)
router.post('/register', asyncHandler(async (req, res) => {
  const data = pick(req.body, [
    'username', 'password', 'email', 'phoneNumber', 'fullName', 'dateOfBirth', 'profileImage', 'city',
  ]);
  for (const k of ['username', 'password', 'email', 'phoneNumber', 'fullName', 'city']) {
    if (data[k] !== undefined && typeof data[k] !== 'string') throw httpError(400, `${k} must be a string`);
  }
  const user = await User.create({ ...data, role: 'user' });
  res.status(201).json({ token: signToken(user), user });
}));

// POST /api/auth/login  (accepts email OR identifier: email / phone / username)
router.post('/login', asyncHandler(async (req, res) => {
  const raw = req.body.identifier ?? req.body.email;
  const identifier = requireString(raw, 'email').trim();
  const password = requireString(req.body.password, 'password');

  const lower = identifier.toLowerCase();
  const normalizedPhone = V.normalizePhone(identifier);
  const query = identifier.includes('@')
    ? { email: lower }
    : { $or: [{ email: lower }, { username: lower }, { phoneNumber: normalizedPhone }] };

  const user = await User.findOne(query).select('+password');
  if (!user) throw httpError(404, 'This email or account is not registered. Please sign up first.');
  if (!user.password) throw httpError(400, `Please sign in with ${user.authProvider || 'social login'}.`);
  if (!(await user.comparePassword(password))) throw httpError(401, 'Incorrect password.');
  if (user.accountStatus !== 'active') throw httpError(403, `Account is ${user.accountStatus}`);
  await User.updateOne({ _id: user._id }, { lastLogin: new Date() });
  res.json({ token: signToken(user), user });
}));

// GET /api/auth/social/accounts?provider=google|facebook
router.get('/social/accounts', asyncHandler(async (req, res) => {
  const provider = String(req.query.provider || '').toLowerCase();
  const filter = provider === 'google' || provider === 'facebook'
    ? { $or: [{ authProvider: provider }, { [`socialIds.${provider}`]: { $exists: true, $ne: null } }] }
    : {};
  const users = await User.find(filter)
    .select('fullName email username profileImage authProvider')
    .sort({ lastLogin: -1, registrationDate: -1 })
    .limit(5)
    .lean();
  res.json({ accounts: users });
}));

// POST /api/auth/social  { provider: "google"|"facebook", email, fullName, providerId? }
router.post('/social', asyncHandler(async (req, res) => {
  const provider = requireString(req.body.provider, 'provider').toLowerCase().trim();
  if (provider !== 'google' && provider !== 'facebook') {
    throw httpError(400, 'provider must be google or facebook');
  }
  const email = requireString(req.body.email, 'email').toLowerCase().trim();
  const fullName = requireString(req.body.fullName, 'fullName').trim();
  const providerId = typeof req.body.providerId === 'string' && req.body.providerId.trim()
    ? req.body.providerId.trim()
    : `${provider}_${email}`;

  let user = await User.findOne({
    $or: [{ email }, { [`socialIds.${provider}`]: providerId }],
  });
  let isNewUser = false;

  if (user) {
    if (user.accountStatus !== 'active') throw httpError(403, `Account is ${user.accountStatus}`);
    user.socialIds = { ...(user.socialIds || {}), [provider]: providerId };
    user.lastLogin = new Date();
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
      authProvider: provider,
      socialIds: { [provider]: providerId },
      city: 'Aswan',
      role: 'user',
      lastLogin: new Date(),
    });
  }

  res.status(isNewUser ? 201 : 200).json({ token: signToken(user), user, isNewUser });
}));

router.get('/me', authenticate, (req, res) => res.json({ user: req.user }));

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
  res.json({ user });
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
  );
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

// POST /api/auth/change-password  { oldPassword, newPassword }  (authenticated)
router.post('/change-password', authenticate, asyncHandler(async (req, res) => {
  const oldPassword = requireString(req.body.oldPassword, 'oldPassword');
  const newPassword = requireString(req.body.newPassword, 'newPassword');
  const user = await User.findById(req.user._id).select('+password');
  if (!user) throw httpError(404, 'User not found');
  if (user.password && !(await user.comparePassword(oldPassword))) {
    throw httpError(401, 'Old password is incorrect.');
  }
  user.password = newPassword;
  await user.save();
  res.json({ updated: true });
}));

// POST /api/auth/forgot-password/verify-phone  { phoneNumber }  (public)
router.post('/forgot-password/verify-phone', asyncHandler(async (req, res) => {
  const rawPhone = requireString(req.body.phoneNumber, 'phoneNumber').trim();
  const normalized = V.normalizePhone(rawPhone);
  const user = await User.findOne({ phoneNumber: normalized }).select('fullName phoneNumber').lean();
  if (!user) throw httpError(404, 'No account found matching this phone number.');
  res.json({ verified: true, fullName: user.fullName });
}));

// POST /api/auth/forgot-password/reset  { phoneNumber, newPassword }  (public)
router.post('/forgot-password/reset', asyncHandler(async (req, res) => {
  const rawPhone = requireString(req.body.phoneNumber, 'phoneNumber').trim();
  const newPassword = requireString(req.body.newPassword, 'newPassword');
  const normalized = V.normalizePhone(rawPhone);
  const user = await User.findOne({ phoneNumber: normalized }).select('+password');
  if (!user) throw httpError(404, 'No account found matching this phone number.');
  user.password = newPassword;
  await user.save();
  res.json({ reset: true });
}));

// GET /api/auth/me/stats  (Profile & Dashboard stats computed from MongoDB)
router.get('/me/stats', authenticate, asyncHandler(async (req, res) => {
  const monthStart = new Date();
  monthStart.setDate(1);
  monthStart.setHours(0, 0, 0, 0);

  const userPostIds = await Post.distinct('_id', { user: req.user._id });
  const { DetectionSession, Detection } = require('../models');
  const userSessionIds = await DetectionSession.distinct('_id', { user: req.user._id });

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

module.exports = router;
