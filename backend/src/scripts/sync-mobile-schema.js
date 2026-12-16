require('dotenv').config();
const mongoose = require('mongoose');
const connectDB = require('../config/db');
const M = require('../models');

async function run() {
  await connectDB();

  // 1. Update Reaction unique index from (user, post) -> (user, post, reactionType)
  const reactionIndexes = await M.Reaction.collection.indexes();
  if (reactionIndexes.some((idx) => idx.name === 'user_1_post_1')) {
    await M.Reaction.collection.dropIndex('user_1_post_1');
    console.log('Dropped legacy index: reactions.user_1_post_1');
  }
  await M.Reaction.syncIndexes();
  console.log('Synced Reaction indexes');

  // 1b. Ensure User.phoneNumber index is sparse (for Google/Facebook accounts without phone)
  const userIndexes = await M.User.collection.indexes();
  const phoneIdx = userIndexes.find((idx) => idx.name === 'phoneNumber_1');
  if (phoneIdx && !phoneIdx.sparse) {
    await M.User.collection.dropIndex('phoneNumber_1');
    console.log('Dropped non-sparse index: users.phoneNumber_1');
  }
  await M.User.syncIndexes();
  console.log('Synced User indexes');

  // 2. Seed FAQs only if collection is empty
  const faqCount = await M.Faq.countDocuments();
  if (faqCount === 0) {
    await M.Faq.create([
      {
        order: 1,
        question: 'How AI hazard detection works',
        answer: 'RoadSafety combines a lightweight CNN vision model with accelerometer and gyroscope vibration patterns to spot potholes and unmarked speed bumps in real time.',
      },
      {
        order: 2,
        question: 'Why detections need verification',
        answer: 'Combining AI camera confidence with driver confirmations and sensor telemetry prevents false positives from shadows or harmless road markings.',
      },
      {
        order: 3,
        question: 'Report incorrect hazard information',
        answer: 'Tap any hazard pin on the Map or open the Report Hazard screen to submit updated location details or mark an obstruction as cleared.',
      },
      {
        order: 4,
        question: 'Community safety guidelines',
        answer: 'Only capture photos or submit manual reports when your vehicle is safely parked. RoadSafety alerts assist awareness and never replace road signs.',
      },
    ]);
    console.log('Inserted 4 default FAQ items');
  } else {
    console.log(`FAQs already present (${faqCount})`);
  }

  // 3. Non-destructive backfill for existing documents
  const userRes = await M.User.updateMany(
    { city: { $exists: false } },
    {
      $set: {
        city: 'Aswan',
        settings: {
          nearbyHazardAlerts: true,
          visionDetection: true,
          motionVerification: true,
          lowDataMode: false,
          anonymizeHazardReports: true,
          showVerifiedBadge: true,
          locationHistory: false,
        },
      },
    }
  );
  console.log(`Users backfilled: ${userRes.modifiedCount}`);

  const hazards = await M.Hazard.find({ recordCode: { $exists: false } });
  for (let i = 0; i < hazards.length; i++) {
    const h = hazards[i];
    h.recordCode = `RS-${4819 + i}`;
    h.verificationSource = h.verificationSource || (h.hazardStatus === 'active' ? 'CNN + motion verified' : 'Community report');
    h.confidencePercent = h.confidencePercent ?? Math.round((h.verificationScore || 0.88) * 100);
    await h.save();
  }
  console.log(`Hazards backfilled: ${hazards.length}`);

  const postRes = await M.Post.updateMany(
    { sharesCount: { $exists: false } },
    { $set: { sharesCount: 0, hazardTag: 'Pothole', isAiVerified: false } }
  );
  console.log(`Posts backfilled: ${postRes.modifiedCount}`);

  const noteRes = await M.Notification.updateMany(
    { severityLabel: { $exists: false } },
    { $set: { severityLabel: 'ROAD ALERT' } }
  );
  console.log(`Notifications backfilled: ${noteRes.modifiedCount}`);

  console.log('Non-destructive schema sync complete!');
  await mongoose.disconnect();
}

run().catch((e) => {
  console.error(e);
  process.exit(1);
});
