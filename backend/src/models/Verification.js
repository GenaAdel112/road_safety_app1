const mongoose = require('mongoose');
const C = require('../config/constants');

const { ObjectId } = mongoose.Schema.Types;

// Verification junction (User <-> Hazard) with extra attributes
const verificationSchema = new mongoose.Schema({
  user: { type: ObjectId, ref: 'User', required: true },
  hazard: { type: ObjectId, ref: 'Hazard', required: true },
  verificationChoice: { type: String, enum: C.VERIFICATION_CHOICES, required: true },
  verificationDate: { type: Date, default: Date.now },
});

// composite primary key: one vote per user per hazard
verificationSchema.index({ user: 1, hazard: 1 }, { unique: true });
verificationSchema.index({ hazard: 1 });

module.exports = mongoose.model('Verification', verificationSchema);
