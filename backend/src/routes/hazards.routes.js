const router = require('express').Router();
const { Hazard, HazardReport, Verification, UserRoute, Detection, User, Post } = require('../models');
const { authenticate, requireAdmin } = require('../middleware/auth');
const { asyncHandler, httpError, pick, parsePage, requireId, oneOf } = require('../utils/http');
const C = require('../config/constants');
const { submitVerification, findNearbyHazards } = require('../services/hazard.service');
const { notifyUsers } = require('../services/notification.service');

// Helper to decorate hazards with user's favorite, vote state, linked post & latest AI detection model info
async function attachUserState(hazards, user) {
  if (!hazards.length) return [];
  const favSet = new Set((user.favoriteHazards || []).map(String));
  const ids = hazards.map((h) => h._id);
  const [votes, detections, linkedPosts] = await Promise.all([
    Verification.find({ user: user._id, hazard: { $in: ids } }).select('hazard verificationChoice').lean(),
    Detection.find({ hazard: { $in: ids }, status: 'confirmed' })
      .select('hazard modelName confidenceScore detectedHazardType detectedAt distanceFromVehicle')
      .sort({ detectedAt: -1 })
      .lean(),
    Post.find({ hazard: { $in: ids } }).select('_id hazard').lean(),
  ]);
  const voteMap = Object.fromEntries(votes.map((v) => [String(v.hazard), v.verificationChoice]));
  const postMap = Object.fromEntries(linkedPosts.map((p) => [String(p.hazard), String(p._id)]));
  const detectionMap = {};
  for (const d of detections) {
    const key = String(d.hazard);
    if (!detectionMap[key]) detectionMap[key] = d;
  }
  return hazards.map((h) => {
    const obj = typeof h.toJSON === 'function' ? h.toJSON() : h;
    const id = String(obj._id);
    const det = detectionMap[id];
    const confPct = obj.confidencePercent ?? (det ? Math.round((det.confidenceScore || 0) * 100) : null);
    const modelName = obj.modelName || (det ? det.modelName : null);
    return {
      ...obj,
      postId: obj.post ? String(obj.post) : (postMap[id] || null),
      modelName,
      confidencePercent: confPct,
      lastDetection: det
        ? {
            modelName: det.modelName,
            confidenceScore: det.confidenceScore,
            detectedHazardType: det.detectedHazardType,
            detectedAt: det.detectedAt,
            distanceFromVehicle: det.distanceFromVehicle,
          }
        : null,
      isFavorite: favSet.has(id),
      isConfirmedByMe: voteMap[id] === 'confirm',
      myVerification: voteMap[id] || null,
    };
  });
}

// GET /api/hazards?status=&type=   (list hazards for mobile map/lists)
router.get('/', authenticate, asyncHandler(async (req, res) => {
  const { limit, skip } = parsePage(req.query);
  const filter = {};
  if (req.query.status) filter.hazardStatus = oneOf(req.query.status, C.HAZARD_STATUS, 'status');
  if (req.query.type) filter.hazardType = oneOf(req.query.type, C.HAZARD_TYPES, 'type');
  const hazards = await Hazard.find(filter).sort({ updatedAt: -1 }).skip(skip).limit(limit).lean();
  const decorated = await attachUserState(hazards, req.user);
  res.json({ count: decorated.length, hazards: decorated });
}));

// GET /api/hazards/favorites   (Favorites screen)
router.get('/favorites', authenticate, asyncHandler(async (req, res) => {
  const favIds = req.user.favoriteHazards || [];
  const hazards = await Hazard.find({ _id: { $in: favIds } }).sort({ updatedAt: -1 }).lean();
  const decorated = await attachUserState(hazards, req.user);
  res.json({ count: decorated.length, hazards: decorated });
}));

// GET /api/hazards/nearby?lat=&lng=&radius=500   (Map screen / proximity alerts)
router.get('/nearby', authenticate, asyncHandler(async (req, res) => {
  const latitude = Number(req.query.lat);
  const longitude = Number(req.query.lng);
  if (!Number.isFinite(latitude) || latitude < -90 || latitude > 90) throw httpError(400, 'lat must be between -90 and 90');
  if (!Number.isFinite(longitude) || longitude < -180 || longitude > 180) throw httpError(400, 'lng must be between -180 and 180');
  const meters = Math.min(Number(req.query.radius) || C.NEARBY.defaultMeters, C.NEARBY.maxMeters);
  const hazards = await findNearbyHazards({ latitude, longitude, meters }).limit(100);
  const decorated = await attachUserState(hazards, req.user);
  res.json({ count: decorated.length, hazards: decorated });
}));

router.get('/:id', authenticate, asyncHandler(async (req, res) => {
  const hazard = await Hazard.findById(requireId(req.params.id)).lean();
  if (!hazard) throw httpError(404, 'Hazard not found');
  const [decorated] = await attachUserState([hazard], req.user);
  res.json({ hazard: decorated });
}));

// PATCH /api/hazards/:id/favorite   (atomic toggle — avoids loading User.profileImage)
router.patch('/:id/favorite', authenticate, asyncHandler(async (req, res) => {
  const id = requireId(req.params.id);
  const existsHazard = await Hazard.exists({ _id: id });
  if (!existsHazard) throw httpError(404, 'Hazard not found');

  const alreadyFav = (req.user.favoriteHazards || []).some((hid) => String(hid) === String(id));
  await User.updateOne(
    { _id: req.user._id },
    alreadyFav
      ? { $pull: { favoriteHazards: id } }
      : { $addToSet: { favoriteHazards: id } }
  );
  res.json({ hazardId: id, isFavorite: !alreadyFav });
}));

// POST /api/hazards/:id/verify  { choice: "confirm" | "reject" }
router.post('/:id/verify', authenticate, asyncHandler(async (req, res) => {
  const choice = oneOf(req.body.choice, C.VERIFICATION_CHOICES, 'choice');
  const hazard = await submitVerification({ userId: req.user._id, hazardId: requireId(req.params.id), choice });
  res.status(201).json({ hazard });
}));

// ---- admin ----
// PATCH /api/hazards/:id  { severityLevel?, hazardStatus?, description? }
router.patch('/:id', authenticate, requireAdmin, asyncHandler(async (req, res) => {
  const hazard = await Hazard.findById(requireId(req.params.id));
  if (!hazard) throw httpError(404, 'Hazard not found');
  const wasResolved = hazard.hazardStatus === 'resolved';
  hazard.set(pick(req.body, ['severityLevel', 'hazardStatus', 'description']));
  await hazard.save();

  if (!wasResolved && hazard.hazardStatus === 'resolved') {
    const [voters, reporters] = await Promise.all([
      Verification.distinct('user', { hazard: hazard._id }),
      HazardReport.distinct('user', { hazard: hazard._id }),
    ]);
    await notifyUsers([...voters, ...reporters], {
      type: 'hazard_resolved', title: 'Hazard resolved', message: `A ${hazard.hazardType} you helped report has been resolved.`,
    });
  }
  res.json({ hazard });
}));

// DELETE /api/hazards/:id   (only resolved hazards can be removed)
router.delete('/:id', authenticate, requireAdmin, asyncHandler(async (req, res) => {
  const hazard = await Hazard.findById(requireId(req.params.id));
  if (!hazard) throw httpError(404, 'Hazard not found');
  if (hazard.hazardStatus !== 'resolved') throw httpError(409, 'Only resolved hazards can be removed');
  await Promise.all([
    Verification.deleteMany({ hazard: hazard._id }),
    UserRoute.updateMany({ hazards: hazard._id }, { $pull: { hazards: hazard._id } }),
    HazardReport.updateMany({ hazard: hazard._id }, { $unset: { hazard: 1 } }),
    Detection.updateMany({ hazard: hazard._id }, { $unset: { hazard: 1 } }),
  ]);
  await hazard.deleteOne();
  res.json({ deleted: true });
}));

module.exports = router;
