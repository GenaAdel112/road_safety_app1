// usage: node src/scripts/make-admin.js someone@gmail.com
require('dotenv').config();
const mongoose = require('mongoose');
const connectDB = require('../config/db');
const { User } = require('../models');

(async () => {
  const email = (process.argv[2] || '').toLowerCase();
  if (!email) { console.error('Usage: node src/scripts/make-admin.js <email>'); process.exit(1); }
  await connectDB();
  const r = await User.updateOne({ email }, { role: 'admin' });
  console.log(r.matchedCount ? `${email} is now an admin` : `No user with email ${email}`);
  await mongoose.disconnect();
})();
