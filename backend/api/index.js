const app = require('../src/app');
const connectDB = require('../src/config/db');
const { secret } = require('../src/middleware/auth');

module.exports = async (req, res) => {
  try {
    secret(); // ensure JWT_SECRET is configured on Vercel
    await connectDB();
    return app(req, res);
  } catch (err) {
    console.error('Vercel handler error:', err);
    return res.status(500).json({ error: { message: 'Server initialization failed' } });
  }
};
