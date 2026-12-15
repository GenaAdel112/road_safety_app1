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
  if (!user || !(await user.comparePassword(password))) throw httpError(401, 'Invalid email or password');
  if (user.accountStatus !== 'active') throw httpError(403, `Account is ${user.accountStatus}`);
  await User.updateOne({ _id: user._id }, { lastLogin: new Date() });
  res.json({ token: signToken(user), user });
}));

router.get('/me', authenticate, (req, res) => res.json({ user: req.user }));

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

// GET /api/auth/me/stats  (Profile & Dashboard stats computed from MongoDB)
router.get('/me/stats', authenticate, asyncHandler(async (req, res) => {
  const monthStart = new Date();
  monthStart.setDate(1);
  monthStart.setHours(0, 0, 0, 0);

  const userPostIds = await Post.distinct('_id', { user: req.user._id });
  const [postsCount, likesCount, approvedCount, monthlyVerified] = await Promise.all([
    Post.countDocuments({ user: req.user._id }),
    Reaction.countDocuments({ post: { $in: userPostIds }, reactionType: 'like' }),
    Reaction.countDocuments({ post: { $in: userPostIds }, reactionType: 'helpful' }),
    HazardReport.countDocuments({ user: req.user._id, reportStatus: 'approved', createdAt: { $gte: monthStart } }),
  ]);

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
