const router = require('express').Router();
const { Receive } = require('../models');
const { authenticate } = require('../middleware/auth');
const { asyncHandler, httpError, parsePage, requireId } = require('../utils/http');

// GET /api/notifications?unread=true
router.get('/', authenticate, asyncHandler(async (req, res) => {
  const { limit, skip } = parsePage(req.query);
  const filter = { user: req.user._id, ...(req.query.unread === 'true' && { isRead: false }) };
  const [items, unreadCount] = await Promise.all([
    Receive.find(filter).sort({ _id: -1 }).skip(skip).limit(limit).populate('notification').lean(),
    Receive.countDocuments({ user: req.user._id, isRead: false }),
  ]);
  res.json({
    unreadCount,
    notifications: items.filter((r) => r.notification).map((r) => ({
      id: r.notification._id,
      type: r.notification.type,
      title: r.notification.title,
      message: r.notification.message,
      detailedBody: r.notification.detailedBody,
      severityLabel: r.notification.severityLabel,
      relatedHazardTitle: r.notification.relatedHazardTitle,
      relatedHazardMeta: r.notification.relatedHazardMeta,
      hazardId: r.notification.hazardId,
      postId: r.notification.postId,
      createdAt: r.notification.createdAt,
      isRead: r.isRead,
    })),
  });
}));

router.patch('/read-all', authenticate, asyncHandler(async (req, res) => {
  const r = await Receive.updateMany({ user: req.user._id, isRead: false }, { isRead: true });
  res.json({ updated: r.modifiedCount });
}));

router.patch('/:id/read', authenticate, asyncHandler(async (req, res) => {
  const r = await Receive.findOneAndUpdate(
    { user: req.user._id, notification: requireId(req.params.id) }, { isRead: true }, { returnDocument: 'after' });
  if (!r) throw httpError(404, 'Notification not found');
  res.json({ updated: true });
}));

module.exports = router;
