const router = require('express').Router();
const { HazardReport, User } = require('../models');
const { authenticate, requireAdmin } = require('../middleware/auth');
const { asyncHandler, httpError, pick, parsePage, requireId, oneOf } = require('../utils/http');
const C = require('../config/constants');
const { linkOrCreateHazard } = require('../services/hazard.service');
const { notifyUsers } = require('../services/notification.service');

// POST /api/reports   (Report Road Damage — immediately creates/links a map Hazard)
router.post('/', authenticate, asyncHandler(async (req, res) => {
  const data = pick(req.body, [
    'description', 'latitude', 'longitude', 'reportedHazardType', 'severityLevel', 'evidenceImageUrl', 'address',
  ]);
  const { hazard } = await linkOrCreateHazard({
    hazardType: data.reportedHazardType,
    latitude: data.latitude,
    longitude: data.longitude,
    severityLevel: data.severityLevel || (data.reportedHazardType === 'pothole' ? 'high' : 'medium'),
    description: data.description,
    status: 'active',
  });
  if (data.address && !hazard.address) hazard.address = data.address;
  if (data.evidenceImageUrl && !hazard.imageUrl) hazard.imageUrl = data.evidenceImageUrl;
  if (!hazard.verificationSource) hazard.verificationSource = 'Community report';
  await hazard.save();

  const report = await HazardReport.create({
    ...data,
    user: req.user._id,
    hazard: hazard._id,
  });
  res.status(201).json({ report, hazard });
}));

// GET /api/reports/mine   (Track My Report)
router.get('/mine', authenticate, asyncHandler(async (req, res) => {
  const { limit, skip } = parsePage(req.query);
  const reports = await HazardReport.find({ user: req.user._id }).sort({ createdAt: -1 }).skip(skip).limit(limit);
  res.json({ reports });
}));

// GET /api/reports?status=pending   (admin)
router.get('/', authenticate, requireAdmin, asyncHandler(async (req, res) => {
  const status = oneOf(req.query.status || 'pending', C.REVIEW_STATUS, 'status');
  const { limit, skip } = parsePage(req.query);
  const reports = await HazardReport.find({ reportStatus: status })
    .sort({ createdAt: 1 }).skip(skip).limit(limit).populate('user', 'fullName username reputationScore');
  res.json({ reports });
}));

router.get('/:id', authenticate, asyncHandler(async (req, res) => {
  const report = await HazardReport.findById(requireId(req.params.id));
  if (!report || (String(report.user) !== String(req.user._id) && req.user.role !== 'admin')) {
    throw httpError(404, 'Report not found');
  }
  res.json({ report });
}));

// PATCH /api/reports/:id/review  { decision: "approved"|"rejected", severityLevel?, comment? }   (admin)
router.patch('/:id/review', authenticate, requireAdmin, asyncHandler(async (req, res) => {
  const decision = oneOf(req.body.decision, ['approved', 'rejected'], 'decision');
  const report = await HazardReport.findById(requireId(req.params.id));
  if (!report) throw httpError(404, 'Report not found');
  if (report.reportStatus !== 'pending') throw httpError(409, `Report already ${report.reportStatus}`);

  let hazard = null;
  if (decision === 'approved') {
    ({ hazard } = await linkOrCreateHazard({
      hazardType: report.reportedHazardType,
      latitude: report.latitude,
      longitude: report.longitude,
      severityLevel: req.body.severityLevel || report.severityLevel,
      description: report.description,
      status: 'active',
    }));
    report.hazard = hazard._id;
    await User.updateOne({ _id: report.user }, { $inc: { reputationScore: 5 } });
  }
  report.reportStatus = decision;
  await report.save();

  const approved = decision === 'approved';
  await notifyUsers([report.user], {
    type: approved ? 'report_approved' : 'report_rejected',
    title: approved ? 'Report approved' : 'Report rejected',
    message: (typeof req.body.comment === 'string' && req.body.comment) ||
      (approved ? 'Thanks! Your report was approved and the hazard is now on the map.' : 'Your report was reviewed and rejected.'),
  });
  res.json({ report, hazard });
}));

module.exports = router;
