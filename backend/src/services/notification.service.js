const { Notification, Receive } = require('../models');

// one Notification document + one Receive row per recipient
async function notifyUsers(userIds, { type, title, message }) {
  const ids = [...new Set(userIds.filter(Boolean).map(String))];
  if (!ids.length) return null;
  const notification = await Notification.create({ type, title, message });
  await Receive.insertMany(ids.map((user) => ({ user, notification: notification._id })));
  return notification;
}

module.exports = { notifyUsers };
