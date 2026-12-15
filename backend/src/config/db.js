const dns = require('dns');
const mongoose = require('mongoose');

let cachedPromise = null;

module.exports = async function connectDB() {
  if (mongoose.connection.readyState === 1) {
    return mongoose.connection;
  }
  if (cachedPromise) {
    return cachedPromise;
  }

  const uri = process.env.MONGO_URI || 'mongodb://127.0.0.1:27017/road_safety';
  if (uri.startsWith('mongodb+srv://')) {
    try {
      // Avoids querySrv ECONNREFUSED on Windows resolvers that block SRV queries
      dns.setServers(['8.8.8.8', '1.1.1.1']);
    } catch (_) {
      // Keep system DNS if overriding is disallowed
    }
  }

  mongoose.set('strictQuery', true);
  cachedPromise = mongoose.connect(uri).then(async () => {
    console.log('MongoDB connected');
    // Build all indexes (unique, 2dsphere, ...) defined in the models
    await Promise.all(Object.values(mongoose.models).map((m) => m.init()));
    return mongoose.connection;
  }).catch((err) => {
    cachedPromise = null;
    throw err;
  });

  return cachedPromise;
};
