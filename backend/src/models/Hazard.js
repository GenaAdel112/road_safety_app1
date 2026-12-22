const mongoose = require('mongoose');
const C = require('../config/constants');
const V = require('../utils/validators');
const geoPlugin = require('../utils/geoPlugin');

const hazardSchema = new mongoose.Schema(
  {
    hazardType: { type: String, enum: C.HAZARD_TYPES, required: true },
    description: { type: String, trim: true, maxlength: 500 },
    latitude: V.latitudeField(),
    longitude: V.longitudeField(),
    address: { type: String, trim: true, maxlength: 200 },
    severityLevel: { type: String, enum: C.SEVERITY_LEVELS, default: 'low' },
    hazardStatus: { type: String, enum: C.HAZARD_STATUS, default: 'pending' },
    verificationScore: { type: Number, default: 0, min: 0, max: 1 },
    confirmationCount: { type: Number, default: 0, min: 0 },
    rejectionCount: { type: Number, default: 0, min: 0 },
    firstDetectedAt: { type: Date, default: Date.now },
    lastDetectedAt: {
      type: Date, default: Date.now,
      validate: {
        validator(v) { return !this.firstDetectedAt || v >= this.firstDetectedAt; },
        message: 'lastDetectedAt cannot be before firstDetectedAt',
      },
    },

    // EXTENSIONS for mobile app UI (not in ERD image)
    recordCode: { type: String, trim: true, maxlength: 30 },
    imageUrl: { type: String, validate: V.urlValidator },
    verificationSource: { type: String, trim: true, maxlength: 120, default: 'Community report' },
    confidencePercent: { type: Number, min: 0, max: 100 },
    modelName: { type: String, trim: true, maxlength: 80 },
    post: { type: mongoose.Schema.Types.ObjectId, ref: 'Post' },
  },
  { timestamps: true }
);

hazardSchema.plugin(geoPlugin);
hazardSchema.index({ hazardStatus: 1, hazardType: 1 });
hazardSchema.index({ hazardStatus: 1, updatedAt: -1 });
hazardSchema.index({ updatedAt: -1 });

module.exports = mongoose.model('Hazard', hazardSchema);
