const express = require('express');
const cors = require('cors');
const errorHandler = require('./middleware/error');

const app = express();
app.use(cors());
app.use(express.json({ limit: '1mb' }));

app.get('/health', (req, res) => res.json({ status: 'ok' }));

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
