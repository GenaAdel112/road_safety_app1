require('dotenv').config();
const app = require('./src/app');
const connectDB = require('./src/config/db');
const { secret } = require('./src/middleware/auth');

secret(); // fail fast if JWT_SECRET is missing
const PORT = process.env.PORT || 3000;

connectDB().then(() => {
  app.listen(PORT, () => console.log(`Server running on http://localhost:${PORT}`));
}).catch((e) => { console.error(e); process.exit(1); });
