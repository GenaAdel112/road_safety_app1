const router = require('express').Router();
const { Post, Reaction, User } = require('../models');
const { authenticate, requireAdmin } = require('../middleware/auth');
const { asyncHandler, httpError, pick, parsePage, requireId, oneOf } = require('../utils/http');
const C = require('../config/constants');
const { notifyUsers } = require('../services/notification.service');

const visibleTo = (user) => ({
  $or: [{ visibility: 'public', status: { $in: ['approved', 'pending'] } }, { user: user._id }],
});

// POST /api/posts   (AI-model or pendingApproval posts start as "pending"; regular posts go live)
router.post('/', authenticate, asyncHandler(async (req, res) => {
  const data = pick(req.body, [
    'content', 'postType', 'mediaUrl', 'mediaType', 'location', 'visibility', 'hazardTag',
    'isAiVerified', 'hazard', 'latitude', 'longitude',
  ]);
  if (data.hazard) requireId(data.hazard);
  const shouldPend =
    data.visibility === 'private' ||
    data.isAiVerified === true ||
    req.body.pendingApproval === true;
  const status = shouldPend ? 'pending' : 'approved';
  const post = await Post.create({ ...data, user: req.user._id, status });
  await post.populate([
    { path: 'user', select: 'fullName username profileImage' },
    { path: 'hazard', select: 'hazardType severityLevel hazardStatus confidencePercent verificationSource modelName address latitude longitude' },
  ]);
  res.status(201).json({ post });
}));

// GET /api/posts   community feed: public posts (approved + pending, excluding rejected) + my own
router.get('/', authenticate, asyncHandler(async (req, res) => {
  const { limit, skip } = parsePage(req.query);
  const posts = await Post.find(visibleTo(req.user)).sort({ createdAt: -1 }).skip(skip).limit(limit)
    .populate('user', 'fullName username profileImage')
    .populate('hazard', 'hazardType severityLevel hazardStatus confidencePercent verificationSource modelName address latitude longitude')
    .lean();
  const ids = posts.map((p) => p._id);

  const [counts, mine] = await Promise.all([
    Reaction.aggregate([
      { $match: { post: { $in: ids } } },
      { $group: { _id: { post: '$post', type: '$reactionType' }, count: { $sum: 1 } } },
    ]),
    Reaction.find({ user: req.user._id, post: { $in: ids } }).lean(),
  ]);
  const countMap = {};
  counts.forEach((c) => { (countMap[String(c._id.post)] ||= {})[c._id.type] = c.count; });
  const mineTypesMap = {};
  mine.forEach((r) => { (mineTypesMap[String(r.post)] ||= []).push(r.reactionType); });

  res.json({
    posts: posts.map((p) => {
      const pid = String(p._id);
      const myReactions = mineTypesMap[pid] || [];
      return {
        ...p,
        reactions: countMap[pid] || {},
        myReactions,
        myReaction: myReactions[0] || null,
        isLiked: myReactions.includes('like'),
        isApproved: myReactions.includes('helpful'),
      };
    }),
  });
}));

// GET /api/posts/admin?status=pending  (admin moderation queue)
router.get('/admin', authenticate, requireAdmin, asyncHandler(async (req, res) => {
  const status = oneOf(req.query.status || 'pending', C.REVIEW_STATUS, 'status');
  const { limit, skip } = parsePage(req.query);
  const posts = await Post.find({ status }).sort({ createdAt: 1 }).skip(skip).limit(limit)
    .populate('user', 'fullName username').lean();
  res.json({ posts });
}));

// PATCH /api/posts/:id/review  { decision }  (admin)
router.patch('/:id/review', authenticate, requireAdmin, asyncHandler(async (req, res) => {
  const decision = oneOf(req.body.decision, ['approved', 'rejected'], 'decision');
  const post = await Post.findById(requireId(req.params.id));
  if (!post) throw httpError(404, 'Post not found');
  if (post.status !== 'pending') throw httpError(409, `Post already ${post.status}`);
  post.status = decision;
  post.reviewedBy = req.user._id;
  post.reviewedAt = new Date();
  await post.save();
  const approved = decision === 'approved';
  await notifyUsers([post.user], {
    type: approved ? 'report_approved' : 'report_rejected',
    title: approved ? 'Post approved' : 'Post rejected',
    message: approved ? 'Your post is now visible to the community.' : 'Your post was reviewed and rejected.',
  });
  res.json({ post });
}));

// PATCH /api/posts/:id  (owner or admin edits post)
router.patch('/:id', authenticate, asyncHandler(async (req, res) => {
  const post = await Post.findById(requireId(req.params.id));
  if (!post || (String(post.user) !== String(req.user._id) && req.user.role !== 'admin')) {
    throw httpError(404, 'Post not found');
  }
  const updates = pick(req.body, ['content', 'postType', 'mediaUrl', 'mediaType', 'location', 'visibility', 'hazardTag']);
  if (req.body.mediaUrl === null) {
    post.mediaUrl = undefined;
    post.mediaType = 'none';
    delete updates.mediaUrl;
    delete updates.mediaType;
  }
  Object.assign(post, updates);
  await post.save();
  await post.populate('user', 'fullName username profileImage');
  res.json({ post });
}));

// DELETE /api/posts/:id  (owner or admin)
router.delete('/:id', authenticate, asyncHandler(async (req, res) => {
  const post = await Post.findById(requireId(req.params.id));
  if (!post || (String(post.user) !== String(req.user._id) && req.user.role !== 'admin')) throw httpError(404, 'Post not found');
  await Reaction.deleteMany({ post: post._id });
  await post.deleteOne();
  res.json({ deleted: true });
}));

// POST /api/posts/:id/share   increment share counter
router.post('/:id/share', authenticate, asyncHandler(async (req, res) => {
  const post = await Post.findOneAndUpdate(
    { _id: requireId(req.params.id), ...visibleTo(req.user) },
    { $inc: { sharesCount: 1 } },
    { returnDocument: 'after' }
  );
  if (!post) throw httpError(404, 'Post not found');
  res.json({ postId: post._id, sharesCount: post.sharesCount });
}));

// PUT /api/posts/:id/reaction  { reactionType }   one reaction per (user, post, type)
router.put('/:id/reaction', authenticate, asyncHandler(async (req, res) => {
  const reactionType = oneOf(req.body.reactionType, C.REACTION_TYPES, 'reactionType');
  const post = await Post.findOne({ _id: requireId(req.params.id), ...visibleTo(req.user) });
  if (!post) throw httpError(404, 'Post not found');
  if (reactionType === 'helpful' && String(post.user) === String(req.user._id)) {
    throw httpError(400, 'You cannot give score to your own post');
  }
  const existing = await Reaction.findOne({ user: req.user._id, post: post._id, reactionType });
  let reaction;
  try {
    reaction = await Reaction.findOneAndUpdate(
      { user: req.user._id, post: post._id, reactionType },
      { reactionDate: new Date() },
      { upsert: true, returnDocument: 'after', runValidators: true, setDefaultsOnInsert: true }
    );
  } catch (err) {
    // Self-heal legacy unique index (user_1_post_1) in MongoDB Atlas if present
    if (err && err.code === 11000) {
      await Reaction.collection.dropIndex('user_1_post_1').catch(() => {});
      await Reaction.syncIndexes().catch(() => {});
      reaction = await Reaction.findOneAndUpdate(
        { user: req.user._id, post: post._id, reactionType },
        { reactionDate: new Date() },
        { upsert: true, returnDocument: 'after', runValidators: true, setDefaultsOnInsert: true }
      );
    } else {
      throw err;
    }
  }
  if (!existing && reactionType === 'helpful') {
    await User.updateOne({ _id: post.user }, { $inc: { reputationScore: 1 } });
  }
  const [me, author] = await Promise.all([
    User.findById(req.user._id).select('reputationScore').lean(),
    User.findById(post.user).select('reputationScore').lean(),
  ]);
  res.json({
    reaction,
    reputationScore: me?.reputationScore ?? req.user.reputationScore,
    authorReputationScore: author?.reputationScore ?? 0,
  });
}));

router.delete('/:id/reaction', authenticate, asyncHandler(async (req, res) => {
  const filter = { user: req.user._id, post: requireId(req.params.id) };
  const rt = req.query.reactionType || req.body?.reactionType;
  if (rt) {
    filter.reactionType = oneOf(rt, C.REACTION_TYPES, 'reactionType');
  }
  const deleted = await Reaction.findOneAndDelete(filter);
  let authorScore = null;
  if (deleted && deleted.reactionType === 'helpful') {
    const targetPost = await Post.findById(deleted.post).select('user').lean();
    if (targetPost) {
      await User.updateOne(
        { _id: targetPost.user, reputationScore: { $gt: 0 } },
        { $inc: { reputationScore: -1 } }
      );
      const author = await User.findById(targetPost.user).select('reputationScore').lean();
      authorScore = author?.reputationScore ?? 0;
    }
  }
  const me = await User.findById(req.user._id).select('reputationScore').lean();
  res.json({
    deleted: true,
    reputationScore: me?.reputationScore ?? req.user.reputationScore,
    authorReputationScore: authorScore,
  });
}));

module.exports = router;
