const mongoose = require('mongoose');
const C = require('../config/constants');
const V = require('../utils/validators');
const geoPlugin = require('../utils/geoPlugin');

const { ObjectId } = mongoose.Schema.Types;

const detectionSchema = new mongoose.Schema({
  session: { type: ObjectId, ref: 'DetectionSession', required: true },
  hazard: { type: ObjectId, ref: 'Hazard' }, // filled when the detection is merged into a hazard
  detectedAt: { type: Date, default: Date.now }, // D_time
  latitude: V.latitudeField(),
  longitude: V.longitudeField(),
  detectedHazardType: { type: String, enum: C.HAZARD_TYPES, required: true },
  confidenceScore: { type: Number, required: true, min: [0, 'Confidence must be 0-1'], max: [1, 'Confidence must be 0-1'] },
  estimatedSeverity: { type: String, enum: C.SEVERITY_LEVELS },
  imageUrl: { type: String, validate: V.urlValidator },
  distanceFromVehicle: { type: Number, min: [0, 'Distance cannot be negative'] }, // meters
  status: { type: String, enum: C.DETECTION_STATUS, default: 'pending' },
  modelName: { type: String, required: true, trim: true },
});

detectionSchema.plugin(geoPlugin);
detectionSchema.index({ session: 1, detectedAt: -1 });
detectionSchema.index({ hazard: 1, status: 1, detectedAt: -1 });
detectionSchema.index({ status: 1, detectedAt: -1 });

module.exports = mongoose.model('Detection', detectionSchema);
