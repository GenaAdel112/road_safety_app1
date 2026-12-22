const mongoose = require('mongoose');
const C = require('../config/constants');

const notificationSchema = new mongoose.Schema(
  {
    type: { type: String, enum: C.NOTIFICATION_TYPES, required: true },
    title: { type: String, required: true, trim: true, maxlength: 100 },
    message: { type: String, required: true, trim: true, maxlength: 500 },
    // EXTENSIONS for mobile Notification Detailed screen
    detailedBody: { type: String, trim: true, maxlength: 1000 },
    severityLabel: { type: String, trim: true, maxlength: 60 },
    relatedHazardTitle: { type: String, trim: true, maxlength: 120 },
    relatedHazardMeta: { type: String, trim: true, maxlength: 160 },
    hazardId: { type: mongoose.Schema.Types.ObjectId, ref: 'Hazard' },
    postId: { type: mongoose.Schema.Types.ObjectId, ref: 'Post' },
  },
  { timestamps: { createdAt: true, updatedAt: false } }
);

module.exports = mongoose.model('Notification', notificationSchema);
