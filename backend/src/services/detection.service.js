const { Detection } = require('../models');
const { AI_RULES: R } = require('../config/constants');
const { linkOrCreateHazard } = require('./hazard.service');

// AI model output -> Detection record -> (merged into / creates) a Hazard
async function ingestDetection(session, data) {
  const detection = new Detection({ ...data, session: session._id });
  await detection.validate(); // surface validation errors before branching

  if (detection.confidenceScore < R.minConfidence) {
    detection.status = 'discarded';
    await detection.save();
    return { detection, hazard: null };
  }
  const { hazard, created } = await linkOrCreateHazard({
    hazardType: detection.detectedHazardType,
    latitude: detection.latitude,
    longitude: detection.longitude,
    severityLevel: detection.estimatedSeverity,
    description: `Detected by ${detection.modelName}`,
    status: detection.confidenceScore >= R.autoActivateConfidence ? 'active' : 'pending',
  });
  detection.hazard = hazard._id;
  detection.status = 'confirmed';
  await detection.save();
  return { detection, hazard, hazardCreated: created };
}

module.exports = { ingestDetection };
