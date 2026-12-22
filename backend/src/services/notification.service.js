const { Notification, Receive, User } = require('../models');

// Lazy-init Firebase Admin if FIREBASE_SERVICE_ACCOUNT_JSON is provided
let _messaging = null;
function getFcmMessaging() {
  if (_messaging !== null) return _messaging || null;
  try {
    const raw = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
    if (!raw) {
      _messaging = false;
      return null;
    }
    // eslint-disable-next-line global-require
    const admin = require('firebase-admin');
    if (!admin.apps.length) {
      admin.initializeApp({ credential: admin.credential.cert(JSON.parse(raw)) });
    }
    _messaging = admin.messaging();
    return _messaging;
  } catch (err) {
    _messaging = false;
    return null;
  }
}

// one Notification document + one Receive row per recipient + optional FCM push
async function notifyUsers(userIds, {
  type,
  title,
  message,
  detailedBody,
  severityLabel,
  relatedHazardTitle,
  relatedHazardMeta,
  hazardId,
  postId,
}) {
  const ids = [...new Set(userIds.filter(Boolean).map(String))];
  if (!ids.length) return null;
  const notification = await Notification.create({
    type,
    title,
    message,
    ...(detailedBody && { detailedBody }),
    ...(severityLabel && { severityLabel }),
    ...(relatedHazardTitle && { relatedHazardTitle }),
    ...(relatedHazardMeta && { relatedHazardMeta }),
    ...(hazardId && { hazardId }),
    ...(postId && { postId }),
  });
  await Receive.insertMany(ids.map((user) => ({ user, notification: notification._id })));

  const messaging = getFcmMessaging();
  if (messaging) {
    const users = await User.find({ _id: { $in: ids } }).select('deviceTokens').lean();
    const tokens = [...new Set(users.flatMap((u) => u.deviceTokens || []).filter(Boolean))];
    if (tokens.length) {
      await messaging.sendEachForMulticast({
        tokens,
        notification: { title, body: message },
        data: { type: String(type), notificationId: String(notification._id) },
      }).catch(() => {});
    }
  }
  return notification;
}

module.exports = { notifyUsers };
