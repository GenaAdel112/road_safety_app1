const mongoose = require('mongoose');
const C = require('../config/constants');
const V = require('../utils/validators');

const { ObjectId } = mongoose.Schema.Types;

const resolutionRequestSchema = new mongoose.Schema({
  user: { type: ObjectId, ref: 'User', required: true, index: true },
  hazard: { type: ObjectId, ref: 'Hazard', required: true, index: true },
  description: { type: String, required: [true, 'Description is required'], trim: true, minlength: 5, maxlength: 1000 },
  evidenceImageUrl: { type: String, validate: V.urlValidator },
  requestDate: { type: Date, default: Date.now },
  status: { type: String, enum: C.REVIEW_STATUS, default: 'pending' },
  adminComment: { type: String, trim: true, maxlength: 500 },
  reviewDate: Date,
  reviewedBy: { type: ObjectId, ref: 'User' },
});

// only one pending request per user per hazard
resolutionRequestSchema.index(
  { user: 1, hazard: 1 },
  { unique: true, partialFilterExpression: { status: 'pending' } }
);

resolutionRequestSchema.pre('validate', async function () {
  if (this.status === 'pending') return;
  if (!this.reviewedBy) this.invalidate('reviewedBy', 'reviewedBy is required once the request is reviewed');
  if (!this.reviewDate) this.invalidate('reviewDate', 'reviewDate is required once the request is reviewed');
  if (this.status === 'rejected' && !this.adminComment) {
    this.invalidate('adminComment', 'A comment is required when rejecting a request');
  }
  if (this.reviewedBy) {
    const admin = await mongoose.model('User').exists({ _id: this.reviewedBy, role: 'admin' });
    if (!admin) this.invalidate('reviewedBy', 'Reviewer must be an admin');
  }
});

resolutionRequestSchema.index({ status: 1, requestDate: 1 });

module.exports = mongoose.model('ResolutionRequest', resolutionRequestSchema);
