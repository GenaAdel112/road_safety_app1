const router = require('express').Router();
const { UserRoute, Hazard } = require('../models');
const { authenticate } = require('../middleware/auth');
const { asyncHandler, httpError, pick, parsePage, requireId } = require('../utils/http');

// POST /api/user-routes   (save a calculated route, with the hazards found along it)
router.post('/', authenticate, asyncHandler(async (req, res) => {
  const data = pick(req.body, [
    'originLatitude', 'originLongitude', 'destinationLatitude', 'destinationLongitude',
    'routeDistance', 'routeData', 'estimatedDuration', 'hazards',
    'originLabel', 'destinationLabel', 'statusNote',
  ]);
  if (data.hazards !== undefined) {
    if (!Array.isArray(data.hazards)) throw httpError(400, 'hazards must be an array of ids');
    data.hazards.forEach(requireId);
    const found = await Hazard.countDocuments({ _id: { $in: data.hazards } });
    if (found !== new Set(data.hazards.map(String)).size) throw httpError(400, 'Some hazards do not exist');
  }
  const route = await UserRoute.create({ ...data, user: req.user._id });
  res.status(201).json({ route });
}));

router.get('/mine', authenticate, asyncHandler(async (req, res) => {
  const { limit, skip } = parsePage(req.query);
  const routes = await UserRoute.find({ user: req.user._id }).sort({ createdAt: -1 }).skip(skip).limit(limit)
    .populate('hazards', 'hazardType severityLevel latitude longitude')
    .lean();
  res.json({ routes });
}));

router.delete('/:id', authenticate, asyncHandler(async (req, res) => {
  const r = await UserRoute.deleteOne({ _id: requireId(req.params.id), user: req.user._id });
  if (!r.deletedCount) throw httpError(404, 'Route not found');
  res.json({ deleted: true });
}));

module.exports = router;
