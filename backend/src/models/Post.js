const mongoose = require('mongoose');
const C = require('../config/constants');
const V = require('../utils/validators');

const { ObjectId } = mongoose.Schema.Types;

const postSchema = new mongoose.Schema(
  {
    user: { type: ObjectId, ref: 'User', required: true, index: true },
    content: { type: String, trim: true, maxlength: [2000, 'Post is too long (max 2000 chars)'] },
    postType: { type: String, enum: C.POST_TYPES, default: 'general' },
    mediaUrl: { type: String, validate: V.urlValidator },
    mediaType: { type: String, enum: C.MEDIA_TYPES, default: 'none' },
    location: { type: String, trim: true, maxlength: 200 }, // P_Location (place name)
    visibility: { type: String, enum: C.VISIBILITY, default: 'public' },

    // EXTENSION (not in the schema image): needed for "Approve / Reject community posts" & mobile UI
    status: { type: String, enum: C.REVIEW_STATUS, default: 'pending' },
    reviewedBy: { type: ObjectId, ref: 'User' },
    reviewedAt: Date,
    hazardTag: { type: String, trim: true, maxlength: 40 },
    hazard: { type: ObjectId, ref: 'Hazard' },
    detection: { type: ObjectId, ref: 'Detection' },
    latitude: { type: Number, min: -90, max: 90 },
    longitude: { type: Number, min: -180, max: 180 },
    isAiVerified: { type: Boolean, default: false },
    sharesCount: { type: Number, default: 0, min: 0 },
  },
  { timestamps: true }
);

postSchema.pre('validate', function () {
  if (!this.content && !this.mediaUrl) this.invalidate('content', 'Post must have text or media');
  if (this.mediaUrl && this.mediaType === 'none') this.invalidate('mediaType', 'mediaType is required when mediaUrl is set');
  if (!this.mediaUrl && this.mediaType !== 'none') this.invalidate('mediaUrl', 'mediaUrl is required when mediaType is set');
});

postSchema.index({ status: 1, visibility: 1, createdAt: -1 });
postSchema.index({ visibility: 1, status: 1, createdAt: -1 });
postSchema.index({ user: 1, createdAt: -1 });
postSchema.index({ hazard: 1 });

module.exports = mongoose.model('Post', postSchema);
