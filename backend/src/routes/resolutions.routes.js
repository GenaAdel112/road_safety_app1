const router = require('express').Router();
const { ResolutionRequest, Hazard, Verification, HazardReport } = require('../models');
const { authenticate, requireAdmin } = require('../middleware/auth');
const { asyncHandler, httpError, pick, parsePage, requireId, requireString, oneOf } = require('../utils/http');
const C = require('../config/constants');
const { notifyUsers } = require('../services/notification.service');

// POST /api/resolution-requests  { hazardId, description, evidenceImageUrl? }
router.post('/', authenticate, asyncHandler(async (req, res) => {
  const hazard = await Hazard.findById(requireId(req.body.hazardId));
  if (!hazard || hazard.hazardStatus !== 'active') throw httpError(404, 'Active hazard not found');
  try {
    const request = await ResolutionRequest.create({
      ...pick(req.body, ['description', 'evidenceImageUrl']), user: req.user._id, hazard: hazard._id,
    });
    res.status(201).json({ request });
  } catch (e) {
    if (e.code === 11000) throw httpError(409, 'You already have a pending request for this hazard');
    throw e;
  }
}));

router.get('/mine', authenticate, asyncHandler(async (req, res) => {
  const requests = await ResolutionRequest.find({ user: req.user._id }).sort({ requestDate: -1 }).limit(50).lean();
  res.json({ requests });
}));

// GET /api/resolution-requests?status=pending  (admin)
router.get('/', authenticate, requireAdmin, asyncHandler(async (req, res) => {
  const status = oneOf(req.query.status || 'pending', C.REVIEW_STATUS, 'status');
  const { limit, skip } = parsePage(req.query);
  const requests = await ResolutionRequest.find({ status }).sort({ requestDate: 1 }).skip(skip).limit(limit)
    .populate('user', 'fullName username').populate('hazard', 'hazardType severityLevel address').lean();
  res.json({ requests });
}));

// PATCH /api/resolution-requests/:id/review  { decision, adminComment }  (admin)
router.patch('/:id/review', authenticate, requireAdmin, asyncHandler(async (req, res) => {
  const decision = oneOf(req.body.decision, ['approved', 'rejected'], 'decision');
  const request = await ResolutionRequest.findById(requireId(req.params.id));
  if (!request) throw httpError(404, 'Request not found');
  if (request.status !== 'pending') throw httpError(409, `Request already ${request.status}`);

  if (typeof req.body.adminComment === 'string') request.adminComment = req.body.adminComment;
  request.status = decision;
  request.reviewedBy = req.user._id;
  request.reviewDate = new Date();
  await request.save(); // validates "comment required when rejecting" + "reviewer must be admin"

  if (decision === 'approved') {
    const hazard = await Hazard.findByIdAndUpdate(request.hazard, { hazardStatus: 'resolved' }, { returnDocument: 'after' });
    const [voters, reporters] = await Promise.all([
      Verification.distinct('user', { hazard: request.hazard }),
      HazardReport.distinct('user', { hazard: request.hazard }),
    ]);
    await notifyUsers([...voters, ...reporters, request.user], {
      type: 'hazard_resolved', title: 'Hazard resolved',
      message: `A ${hazard ? hazard.hazardType : 'road'} hazard you helped report has been resolved.`,
    });
  } else {
    await notifyUsers([request.user], {
      type: 'system', title: 'Resolution request rejected', message: request.adminComment,
    });
  }
  res.json({ request });
}));

module.exports = router;
