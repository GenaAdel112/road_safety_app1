const mongoose = require('mongoose');
const C = require('../config/constants');
const V = require('../utils/validators');
const geoPlugin = require('../utils/geoPlugin');

const { ObjectId } = mongoose.Schema.Types;

const hazardReportSchema = new mongoose.Schema(
  {
    user: { type: ObjectId, ref: 'User', required: true, index: true },
    hazard: { type: ObjectId, ref: 'Hazard' }, // set once the report is linked to a hazard
    description: { type: String, trim: true, maxlength: 1000 },
    reportDate: {
      type: Date, default: Date.now,
      validate: { validator: (v) => v <= new Date(Date.now() + 60000), message: 'Report date cannot be in the future' },
    },
    latitude: V.latitudeField(),
    longitude: V.longitudeField(),
    reportedHazardType: { type: String, enum: C.HAZARD_TYPES, required: true },
    severityLevel: { type: String, enum: C.SEVERITY_LEVELS, default: 'low' },
    reportStatus: { type: String, enum: C.REVIEW_STATUS, default: 'pending' },
    evidenceImageUrl: { type: String, validate: V.urlValidator },
    // EXTENSION for mobile app text location input
    address: { type: String, trim: true, maxlength: 200 },
  },
  { timestamps: true }
);

hazardReportSchema.plugin(geoPlugin);
hazardReportSchema.index({ reportStatus: 1, createdAt: -1 });
hazardReportSchema.index({ user: 1, createdAt: -1 });

module.exports = mongoose.model('HazardReport', hazardReportSchema);
