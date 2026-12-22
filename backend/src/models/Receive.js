const mongoose = require('mongoose');

const { ObjectId } = mongoose.Schema.Types;

// "Receives" junction: which user got which notification, and whether it was read
const receiveSchema = new mongoose.Schema({
  user: { type: ObjectId, ref: 'User', required: true },
  notification: { type: ObjectId, ref: 'Notification', required: true },
  isRead: { type: Boolean, default: false },
});

receiveSchema.index({ user: 1, notification: 1 }, { unique: true });
receiveSchema.index({ user: 1, isRead: 1, _id: -1 });
receiveSchema.index({ user: 1, _id: -1 });

module.exports = mongoose.model('Receive', receiveSchema);
