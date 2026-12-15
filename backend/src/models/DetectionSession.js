const mongoose = require('mongoose');
const C = require('../config/constants');

const { ObjectId } = mongoose.Schema.Types;

const detectionSessionSchema = new mongoose.Schema({
  user: { type: ObjectId, ref: 'User', required: true, index: true },
  deviceName: { type: String, required: true, trim: true, maxlength: 80 },
  startTime: { type: Date, default: Date.now },
  endTime: {
    type: Date,
    validate: {
      validator(v) { return !v || v > this.startTime; },
      message: 'endTime must be after startTime',
    },
  },
  sessionStatus: { type: String, enum: C.SESSION_STATUS, default: 'active' },
});

detectionSessionSchema.pre('validate', function () {
  if (this.sessionStatus === 'completed' && !this.endTime) {
    this.invalidate('endTime', 'endTime is required for a completed session');
  }
});

// a user can only have one active session per device
detectionSessionSchema.index(
  { user: 1, deviceName: 1 },
  { unique: true, partialFilterExpression: { sessionStatus: 'active' } }
);

module.exports = mongoose.model('DetectionSession', detectionSessionSchema);
