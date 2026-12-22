const mongoose = require('mongoose');
const V = require('../utils/validators');

const { ObjectId } = mongoose.Schema.Types;

const userRouteSchema = new mongoose.Schema(
  {
    user: { type: ObjectId, ref: 'User', required: true, index: true },
    originLatitude: V.latitudeField(),
    originLongitude: V.longitudeField(),
    destinationLatitude: V.latitudeField(),
    destinationLongitude: V.longitudeField(),
    routeDistance: { type: Number, min: [0, 'Distance cannot be negative'] }, // meters
    routeData: mongoose.Schema.Types.Mixed, // polyline / GeoJSON returned by the maps API
    estimatedDuration: { type: Number, min: [0, 'Duration cannot be negative'] }, // seconds
    // Route_Hazard junction table (M:N) embedded as references
    hazards: {
      type: [{ type: ObjectId, ref: 'Hazard' }],
      validate: { validator: (a) => a.length <= 200, message: 'Too many hazards on one route' },
    },
    // EXTENSIONS for mobile Recent Places labels
    originLabel: { type: String, trim: true, maxlength: 160 },
    destinationLabel: { type: String, trim: true, maxlength: 160 },
    statusNote: { type: String, trim: true, maxlength: 100 },
  },
  { timestamps: { createdAt: true, updatedAt: false } }
);

userRouteSchema.pre('validate', function () {
  if (this.originLatitude === this.destinationLatitude && this.originLongitude === this.destinationLongitude) {
    this.invalidate('destinationLatitude', 'Destination must be different from origin');
  }
});

userRouteSchema.index({ user: 1, createdAt: -1 });

module.exports = mongoose.model('UserRoute', userRouteSchema);
