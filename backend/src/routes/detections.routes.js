const router = require('express').Router();
const { DetectionSession, Detection } = require('../models');
const { authenticate } = require('../middleware/auth');
const { asyncHandler, httpError, pick, parsePage, requireId, requireString } = require('../utils/http');
const { ingestDetection } = require('../services/detection.service');

// GET /api/detection/recent   (Dashboard recent AI detections for current user)
router.get('/recent', authenticate, asyncHandler(async (req, res) => {
  const { limit, skip } = parsePage(req.query);
  const mySessions = await DetectionSession.distinct('_id', { user: req.user._id });
  const detections = await Detection.find({
    ...(mySessions.length ? { session: { $in: mySessions } } : { _id: null }),
  })
    .sort({ detectedAt: -1 })
    .skip(skip)
    .limit(limit)
    .populate('hazard')
    .lean();
  res.json({ count: detections.length, detections });
}));

// POST /api/detection/sessions  { deviceName }
router.post('/sessions', authenticate, asyncHandler(async (req, res) => {
  const deviceName = requireString(req.body.deviceName, 'deviceName');
  try {
    const session = await DetectionSession.create({ user: req.user._id, deviceName });
    res.status(201).json({ session });
  } catch (e) {
    if (e.code === 11000) throw httpError(409, 'An active session already exists for this device');
    throw e;
  }
}));

const ownSession = async (req) => {
  const session = await DetectionSession.findOne({ _id: requireId(req.params.id), user: req.user._id });
  if (!session) throw httpError(404, 'Session not found');
  return session;
};

// POST /api/detection/sessions/:id/detections   (AI Detection Model -> hazard + optional pending post)
router.post('/sessions/:id/detections', authenticate, asyncHandler(async (req, res) => {
  const session = await ownSession(req);
  if (session.sessionStatus !== 'active') throw httpError(409, 'Session is not active');
  const data = pick(req.body, [
    'detectedAt', 'latitude', 'longitude', 'detectedHazardType', 'confidenceScore',
    'estimatedSeverity', 'imageUrl', 'distanceFromVehicle', 'modelName',
    'createPost', 'postContent', 'postLocation', 'hazardTag',
  ]);
  const result = await ingestDetection(session, data);
  res.status(201).json(result);
}));

// PATCH /api/detection/sessions/:id/end
router.patch('/sessions/:id/end', authenticate, asyncHandler(async (req, res) => {
  const session = await ownSession(req);
  if (session.sessionStatus !== 'active') throw httpError(409, 'Session already ended');
  session.sessionStatus = req.body.interrupted === true ? 'interrupted' : 'completed';
  session.endTime = new Date();
  await session.save();
  res.json({ session });
}));

module.exports = router;
