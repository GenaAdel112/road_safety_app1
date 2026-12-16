const { Detection } = require('../models');
const { AI_RULES: R } = require('../config/constants');
const { linkOrCreateHazard } = require('./hazard.service');
const { notifyUsers } = require('./notification.service');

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
  hazard.modelName = detection.modelName || 'YOLO11n-Deployment';
  hazard.confidencePercent = Math.round(detection.confidenceScore * 100);
  hazard.verificationSource = `AI Model (${hazard.modelName})`;
  if (detection.imageUrl && !hazard.imageUrl) {
    hazard.imageUrl = detection.imageUrl;
  }
  await hazard.save();
  detection.hazard = hazard._id;
  detection.status = 'confirmed';
  await detection.save();
  if (session.user) {
    const label = detection.detectedHazardType === 'speed_bump' ? 'Speed Bump' : 'Pothole';
    await notifyUsers([session.user], {
      type: 'proximity_alert',
      title: `${label} detected`,
      message: `AI detected a ${label} (${hazard.confidencePercent}% confidence) and added it to the map.`,
    });
  }
  return { detection, hazard, hazardCreated: created };
}

module.exports = { ingestDetection };
