module.exports = {
  // Minimum age: strictly older than 16 years (e.g. on 22/12/2026, born 21/12/2010 or older).
  MIN_DRIVING_AGE: 16,
  MAX_AGE: 100,

  ROLES: ['user', 'admin'],
  ACCOUNT_STATUS: ['active', 'suspended', 'banned'],

  HAZARD_TYPES: ['pothole', 'crack', 'debris', 'speed_bump', 'flooding', 'accident', 'other'],
  SEVERITY_LEVELS: ['low', 'medium', 'high', 'critical'],
  HAZARD_STATUS: ['pending', 'active', 'resolved', 'rejected'],
  REVIEW_STATUS: ['pending', 'approved', 'rejected'],

  VERIFICATION_CHOICES: ['confirm', 'reject'],
  SESSION_STATUS: ['active', 'completed', 'interrupted'],
  DETECTION_STATUS: ['pending', 'confirmed', 'discarded'],

  POST_TYPES: ['general', 'hazard_alert', 'tip', 'question'],
  MEDIA_TYPES: ['none', 'image', 'video'],
  VISIBILITY: ['public', 'private'],
  REACTION_TYPES: ['like', 'love', 'helpful', 'dislike'],
  NOTIFICATION_TYPES: ['proximity_alert', 'report_approved', 'report_rejected', 'hazard_resolved', 'milestone', 'system'],

  // community verification rules (tune freely)
  VERIFY_RULES: {
    minConfirmationsToActivate: 3,
    minScoreToActivate: 0.7,
    rejectionsToReject: 5,
    scoreBelowToReject: 0.3,
  },

  // AI detections -> hazards
  AI_RULES: {
    minConfidence: 0.55,         // below this the detection is discarded
    autoActivateConfidence: 0.9, // kept for config reference; new AI detections start pending approval
    mergeRadiusMeters: 30,       // same type within this distance = same hazard
  },
  PAGE: { defaultLimit: 20, maxLimit: 50 },
  NEARBY: { defaultMeters: 500, maxMeters: 5000 },
};
