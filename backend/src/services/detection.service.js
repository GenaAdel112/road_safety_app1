const { Detection, Post } = require('../models');
const { AI_RULES: R } = require('../config/constants');
const { linkOrCreateHazard } = require('./hazard.service');
const { notifyUsers } = require('./notification.service');

// AI model output -> Detection record -> (merged into / creates) a pending Hazard + optional pending Post
async function ingestDetection(session, data) {
  const { createPost, postContent, postLocation, hazardTag, ...detectionFields } = data;
  const detection = new Detection({ ...detectionFields, session: session._id });
  await detection.validate(); // surface validation errors before branching

  if (detection.confidenceScore < R.minConfidence) {
    detection.status = 'discarded';
    await detection.save();
    return { detection, hazard: null, post: null, hazardCreated: false };
  }

  const label = detection.detectedHazardType === 'speed_bump' ? 'Speed Bump' : 'Pothole';
  const { hazard, created } = await linkOrCreateHazard({
    hazardType: detection.detectedHazardType,
    latitude: detection.latitude,
    longitude: detection.longitude,
    severityLevel: detection.estimatedSeverity,
    description: `Detected by ${detection.modelName}`,
    address: postLocation || undefined,
    status: 'pending', // AI detections start as pending approval
  });

  hazard.modelName = detection.modelName || 'YOLO11n-Deployment';
  hazard.confidencePercent = Math.round(detection.confidenceScore * 100);
  hazard.verificationSource = `AI Model (${hazard.modelName})`;
  if (postLocation && !hazard.address) {
    hazard.address = postLocation;
  }
  if (detection.imageUrl && !hazard.imageUrl) {
    hazard.imageUrl = detection.imageUrl;
  }

  detection.hazard = hazard._id;
  detection.status = 'confirmed';

  let post = null;
  if (createPost && session.user) {
    const tag = hazardTag || (detection.detectedHazardType === 'speed_bump' ? 'Speed bump' : 'Pothole');
    const coordsText = `${Number(detection.latitude).toFixed(4)}, ${Number(detection.longitude).toFixed(4)}`;
    const content =
      (typeof postContent === 'string' && postContent.trim()) ||
      `AI Live Detection (${hazard.confidencePercent}%): ${label} detected at ${coordsText}.`;

    const postPayload = {
      user: session.user,
      content,
      postType: 'hazard_alert',
      location: (typeof postLocation === 'string' && postLocation.trim()) || `Live GPS (${coordsText})`,
      visibility: 'public',
      status: 'pending', // Pending admin/community approval
      hazardTag: tag,
      hazard: hazard._id,
      detection: detection._id,
      latitude: detection.latitude,
      longitude: detection.longitude,
      isAiVerified: true,
    };
    if (detection.imageUrl) {
      postPayload.mediaUrl = detection.imageUrl;
      postPayload.mediaType = 'image';
    }
    post = await Post.create(postPayload);
    await post.populate([
      { path: 'user', select: 'fullName username profileImage' },
      { path: 'hazard', select: 'hazardType severityLevel hazardStatus confidencePercent verificationSource modelName address latitude longitude' },
    ]);
    hazard.post = post._id;
  }

  await Promise.all([hazard.save(), detection.save()]);

  if (session.user) {
    await notifyUsers([session.user], {
      type: 'proximity_alert',
      title: `${label} detected (Pending approval)`,
      message: `AI detected a ${label} (${hazard.confidencePercent}% confidence). Submitted for approval on the map and community.`,
      detailedBody: `The ${hazard.modelName} model detected a ${label} at ${hazard.address || `${detection.latitude.toFixed(4)}, ${detection.longitude.toFixed(4)}`} with ${hazard.confidencePercent}% confidence. It is currently pending approval.`,
      severityLabel: (detection.estimatedSeverity || 'medium').toUpperCase(),
      relatedHazardTitle: `${label} · ${hazard.address || 'Live GPS'}`,
      relatedHazardMeta: `${hazard.confidencePercent}% AI confidence · Pending approval`,
      hazardId: hazard._id,
      ...(post ? { postId: post._id } : {}),
    });
  }

  return { detection, hazard, post, hazardCreated: created };
}

module.exports = { ingestDetection };
