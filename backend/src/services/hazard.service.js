const { Hazard, Verification } = require('../models');
const { VERIFY_RULES: R } = require('../config/constants');

const httpError = (status, message) => Object.assign(new Error(message), { status });

// A user votes "confirm" / "reject" on a hazard. Counts, score and status are updated automatically.
async function submitVerification({ userId, hazardId, choice }) {
  const hazard = await Hazard.findById(hazardId);
  if (!hazard) throw httpError(404, 'Hazard not found');
  if (['resolved', 'rejected'].includes(hazard.hazardStatus)) {
    throw httpError(409, `Hazard is already ${hazard.hazardStatus}`);
  }

  try {
    await Verification.create({ user: userId, hazard: hazardId, verificationChoice: choice });
  } catch (e) {
    if (e.code === 11000) throw httpError(409, 'You already verified this hazard');
    throw e;
  }

  const confirm = choice === 'confirm';
  const updated = await Hazard.findByIdAndUpdate(
    hazardId,
    {
      $inc: confirm ? { confirmationCount: 1 } : { rejectionCount: 1 },
      ...(confirm ? { $set: { lastDetectedAt: new Date() } } : {}),
    },
    { returnDocument: 'after' }
  );

  const total = updated.confirmationCount + updated.rejectionCount;
  const score = total ? updated.confirmationCount / total : 0;
  let status = updated.hazardStatus;

  if (status === 'pending' && updated.confirmationCount >= R.minConfirmationsToActivate && score >= R.minScoreToActivate) {
    status = 'active';
  }
  if (updated.rejectionCount >= R.rejectionsToReject && score < R.scoreBelowToReject) {
    status = 'rejected';
  }

  return Hazard.findByIdAndUpdate(
    hazardId,
    { verificationScore: Number(score.toFixed(2)), hazardStatus: status },
    { returnDocument: 'after' }
  );
}

// Hazards within `meters` of a point (uses the 2dsphere index), nearest first
function findNearbyHazards({ latitude, longitude, meters = 500, statuses = ['active'], hazardType }) {
  return Hazard.find({
    hazardStatus: { $in: statuses },
    ...(hazardType && { hazardType }),
    location: {
      $near: { $geometry: { type: 'Point', coordinates: [longitude, latitude] }, $maxDistance: meters },
    },
  });
}

// Same type within the merge radius = same hazard (refresh it), otherwise create a new one
async function linkOrCreateHazard({ hazardType, latitude, longitude, severityLevel, description, address, status = 'pending' }) {
  const [existing] = await findNearbyHazards({
    latitude, longitude, hazardType,
    meters: require('../config/constants').AI_RULES.mergeRadiusMeters,
    statuses: ['pending', 'active'],
  }).limit(1);

  if (existing) {
    existing.lastDetectedAt = new Date();
    if (status === 'active' && existing.hazardStatus === 'pending') existing.hazardStatus = 'active';
    await existing.save();
    return { hazard: existing, created: false };
  }
  const hazard = await Hazard.create({ hazardType, latitude, longitude, severityLevel, description, address, hazardStatus: status });
  return { hazard, created: true };
}

module.exports = { submitVerification, findNearbyHazards, linkOrCreateHazard };
