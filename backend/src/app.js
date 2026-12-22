const express = require('express');
const cors = require('cors');
const zlib = require('zlib');
const errorHandler = require('./middleware/error');
const { securityHeaders } = require('./middleware/security');

const app = express();
app.disable('x-powered-by');
app.use(securityHeaders);
app.use(cors());
app.use(express.json({ limit: '5mb' }));

// Lightweight async gzip for medium JSON responses (skips tiny and huge payloads)
app.use((req, res, next) => {
  const accept = req.headers['accept-encoding'] || '';
  if (!accept.includes('gzip')) return next();
  const origJson = res.json.bind(res);
  res.json = (body) => {
    if (res.headersSent) return res;
    const raw = JSON.stringify(body);
    if (raw.length < 1024 || raw.length > 2 * 1024 * 1024) {
      return origJson(body);
    }
    zlib.gzip(Buffer.from(raw, 'utf8'), (err, compressed) => {
      if (err || res.headersSent) return origJson(body);
      res.setHeader('Content-Encoding', 'gzip');
      res.setHeader('Content-Type', 'application/json; charset=utf-8');
      res.setHeader('Content-Length', String(compressed.length));
      res.setHeader('Vary', 'Accept-Encoding');
      res.end(compressed);
    });
    return res;
  };
  next();
});

app.get('/', (req, res) =>
  res.json({ status: 'ok', service: 'RoadSafety API', health: '/health' })
);
app.get('/health', (req, res) => res.json({ status: 'ok' }));

// Permanent Privacy Policy & Data Deletion pages (for Meta / Google Play / App Store)
app.get('/privacy-policy', (req, res) => {
  res.type('html').send(`<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>RoadSafety — Privacy Policy</title>
  <style>
    body{font-family:system-ui,-apple-system,sans-serif;max-width:760px;margin:40px auto;padding:0 20px;line-height:1.6;color:#1f2937}
    h1,h2{color:#111827}
  </style>
</head>
<body>
  <h1>RoadSafety Privacy Policy</h1>
  <p>Effective date: December 2026</p>
  <p>RoadSafety ("we", "our", "the app") helps drivers detect and report road hazards such as potholes and speed bumps.</p>
  <h2>1. Information We Collect</h2>
  <ul>
    <li><strong>Account information:</strong> Name, email address, city, and optional phone number or profile photo when you sign up or sign in using Google or Facebook.</li>
    <li><strong>Hazard &amp; community reports:</strong> Road hazard locations, descriptions, and optional photos submitted by you.</li>
  </ul>
  <h2>2. How We Use Information</h2>
  <p>Your information is used strictly to authenticate your account, display verified road hazards on the map, and send safety alerts.</p>
  <h2>3. Data Sharing</h2>
  <p>We do not sell your personal information to third parties.</p>
  <h2>4. Data Deletion</h2>
  <p>You can request complete deletion of your account and data at any time by following our <a href="/data-deletion">Data Deletion Instructions</a>.</p>
</body>
</html>`);
});

app.get('/data-deletion', (req, res) => {
  res.type('html').send(`<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>RoadSafety — Data Deletion Instructions</title>
  <style>
    body{font-family:system-ui,-apple-system,sans-serif;max-width:760px;margin:40px auto;padding:0 20px;line-height:1.6;color:#1f2937}
    h1,h2{color:#111827}
  </style>
</head>
<body>
  <h1>RoadSafety User Data Deletion Instructions</h1>
  <p>If you signed in to RoadSafety with Facebook, Google, or email and would like your account and associated data permanently deleted:</p>
  <ol>
    <li>Open the RoadSafety app and sign out, or remove RoadSafety from your Facebook Settings &rarr; Apps and Websites.</li>
    <li>Send a deletion request with your registered email address to the RoadSafety support team at <strong>roadsafety.admin@gmail.com</strong>.</li>
    <li>All personal profile data, saved routes, and account credentials will be permanently removed from our database within 7 business days.</li>
  </ol>
</body>
</html>`);
});

app.use('/api/auth', require('./routes/auth.routes'));
app.use('/api/hazards', require('./routes/hazards.routes'));
app.use('/api/reports', require('./routes/reports.routes'));
app.use('/api/resolution-requests', require('./routes/resolutions.routes'));
app.use('/api/posts', require('./routes/posts.routes'));
app.use('/api/user-routes', require('./routes/userRoutes.routes'));
app.use('/api/detection', require('./routes/detections.routes'));
app.use('/api/notifications', require('./routes/notifications.routes'));
app.use('/api/faqs', require('./routes/faqs.routes'));

app.use((req, res) => res.status(404).json({ error: { message: 'Route not found' } }));
app.use(errorHandler);

module.exports = app;
