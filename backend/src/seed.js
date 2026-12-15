require('dotenv').config();
const mongoose = require('mongoose');
const connectDB = require('./config/db');
const M = require('./models');
const { submitVerification } = require('./services/hazard.service');

async function run() {
  await connectDB();
  await Promise.all(Object.values(M).map((m) => m.deleteMany({})));

  const [admin, ahmed, mona] = await M.User.create([
    { username: 'admin_rs', password: 'Passw0rd!123', email: 'roadsafety.admin@gmail.com', phoneNumber: '01012345678',
      fullName: 'Road Safety Admin', dateOfBirth: new Date('1990-03-10'), role: 'admin', city: 'Aswan', reputationScore: 259 },
    { username: 'ahmed_h', password: 'Passw0rd!123', email: 'ahmed.hassan98@gmail.com', phoneNumber: '01112345679',
      fullName: 'Ahmed Hassan', dateOfBirth: new Date('1998-05-14'), city: 'Aswan', reputationScore: 140 },
    { username: 'mona_i', password: 'Passw0rd!123', email: 'mona.ibrahim95@gmail.com', phoneNumber: '+201212345680',
      fullName: 'Mona Ibrahim', dateOfBirth: new Date('1995-11-02'), city: 'Aswan', reputationScore: 185 },
  ]);

  const [h1, h2] = await M.Hazard.create([
    { hazardType: 'pothole', description: 'Large pothole in the right lane', latitude: 24.0889, longitude: 32.8998,
      address: 'Corniche El Nile, Aswan', severityLevel: 'high', recordCode: 'RS-4819',
      verificationSource: 'CNN + motion verified', confidencePercent: 96 },
    { hazardType: 'speed_bump', description: 'Unmarked speed bump near the intersection', latitude: 24.0934, longitude: 32.9012,
      address: 'Nagaa Al Karur, Aswan', severityLevel: 'medium', recordCode: 'RS-4820',
      verificationSource: 'CNN + motion verified', confidencePercent: 94 },
  ]);

  // community votes -> hazard 1 becomes "active" after 3 confirmations
  for (const u of [admin, ahmed, mona]) {
    await submitVerification({ userId: u._id, hazardId: h1._id, choice: 'confirm' });
  }
  await M.User.updateOne({ _id: ahmed._id }, { $set: { favoriteHazards: [h1._id, h2._id] } });

  await M.HazardReport.create({
    user: ahmed._id, hazard: h2._id, description: 'Speed bump needs warning paint', latitude: 24.0934, longitude: 32.9012,
    reportedHazardType: 'speed_bump', severityLevel: 'medium', address: 'Nagaa Al Karur, Aswan',
    evidenceImageUrl: 'https://example.com/img/bump.jpg',
  });

  await M.UserRoute.create({
    user: mona._id, originLatitude: 24.0877, originLongitude: 32.898, destinationLatitude: 24.0969,
    destinationLongitude: 32.9066, routeDistance: 1900, estimatedDuration: 420, hazards: [h1._id, h2._id],
    originLabel: 'Aswan Corniche', destinationLabel: 'Shellal', statusNote: 'Open 24 hours',
  });

  await M.ResolutionRequest.create([
    { user: ahmed._id, hazard: h1._id, description: 'The pothole was repaired today' },
    { user: mona._id, hazard: h2._id, description: 'Warning stripes were added', status: 'approved',
      reviewedBy: admin._id, reviewDate: new Date(), adminComment: 'Confirmed by the municipality' },
  ]);
  await M.Hazard.updateOne({ _id: h2._id }, { hazardStatus: 'resolved' });

  const session = await M.DetectionSession.create({ user: ahmed._id, deviceName: 'Dashcam-01' });
  await M.Detection.create({
    session: session._id, hazard: h1._id, latitude: 24.0889, longitude: 32.8998, detectedHazardType: 'pothole',
    confidenceScore: 0.92, estimatedSeverity: 'high', distanceFromVehicle: 35, modelName: 'yolov8-road-v1',
  });

  const post = await M.Post.create({
    user: mona._id, content: 'Be careful near the Corniche, big pothole!', postType: 'hazard_alert',
    location: 'Aswan Corniche', hazardTag: 'Pothole', isAiVerified: true, sharesCount: 8,
    status: 'approved', reviewedBy: admin._id, reviewedAt: new Date(),
  });
  await M.Reaction.create([
    { user: ahmed._id, post: post._id, reactionType: 'like' },
    { user: ahmed._id, post: post._id, reactionType: 'helpful' },
  ]);

  const note = await M.Notification.create({
    type: 'proximity_alert',
    title: 'Safer route nearby',
    message: 'A high-severity pothole was reported 180 m ahead.',
    detailedBody: 'A high-severity pothole was verified 180 m ahead on Nagaa Al Karur. Consider switching to the parallel Corniche lane or reducing speed before the intersection.',
    severityLabel: 'HIGH DANGER',
    relatedHazardTitle: 'Pothole · Nagaa Al Karur',
    relatedHazardMeta: '96% AI confidence · 180 m',
  });
  await M.Receive.create({ user: mona._id, notification: note._id });

  await M.Faq.create([
    { order: 1, question: 'How AI hazard detection works',
      answer: 'RoadSafety combines a lightweight CNN vision model with accelerometer and gyroscope vibration patterns to spot potholes and unmarked speed bumps in real time.' },
    { order: 2, question: 'Why detections need verification',
      answer: 'Combining AI camera confidence with driver confirmations and sensor telemetry prevents false positives from shadows or harmless road markings.' },
    { order: 3, question: 'Report incorrect hazard information',
      answer: 'Tap any hazard pin on the Map or open the Report Hazard screen to submit updated location details or mark an obstruction as cleared.' },
    { order: 4, question: 'Community safety guidelines',
      answer: 'Only capture photos or submit manual reports when your vehicle is safely parked. RoadSafety alerts assist awareness and never replace road signs.' },
  ]);

  console.log('Seed finished');
  await mongoose.disconnect();
}

run().catch((e) => { console.error(e); process.exit(1); });
