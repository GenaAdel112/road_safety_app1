// Integration tests: run against a REAL MongoDB.
// Safety: needs TEST_MONGO_URI and the database name must end with "_test" (the DB is wiped).
const test = require('node:test');
const assert = require('node:assert');
const mongoose = require('mongoose');

const uri = process.env.TEST_MONGO_URI;
const skip = !uri || !/_test(\?|$)/.test(uri) ? 'set TEST_MONGO_URI=...<dbname>_test to run API tests' : false;

process.env.JWT_SECRET = process.env.JWT_SECRET || 'test-secret-test-secret';

let server, base;
const tokens = {};
const ids = {};

async function api(method, path, body, token) {
  const res = await fetch(base + path, {
    method,
    headers: { 'Content-Type': 'application/json', ...(token && { Authorization: `Bearer ${token}` }) },
    body: body ? JSON.stringify(body) : undefined,
  });
  return { status: res.status, body: await res.json() };
}
const yearsAgo = (n) => { const d = new Date(); d.setFullYear(d.getFullYear() - n - 1); return d.toISOString(); };
const userBody = (n, extra = {}) => ({
  username: `user_${n}`, password: 'Passw0rd!123', email: `person.number${n}@gmail.com`,
  phoneNumber: `0101234567${n}`, fullName: `Person ${String.fromCharCode(64 + n)}`, dateOfBirth: yearsAgo(25), ...extra,
});

test.before(async () => {
  if (skip) return;
  await mongoose.connect(uri);
  await mongoose.connection.dropDatabase();
  const M = require('../models');
  await Promise.all(Object.values(M).map((m) => m.init()));
  server = require('../app').listen(0);
  base = `http://127.0.0.1:${server.address().port}`;
});
test.after(async () => {
  if (skip) return;
  server.close();
  await mongoose.connection.dropDatabase();
  await mongoose.disconnect();
});

test('auth: register / validation / login / me', { skip }, async () => {
  const bad = await api('POST', '/api/auth/register', userBody(1, { dateOfBirth: yearsAgo(15) }));
  assert.strictEqual(bad.status, 400);
  assert.ok(bad.body.error.fields.dateOfBirth);

  const typo = await api('POST', '/api/auth/register', userBody(1, { email: 'ahmed.hassan@gmial.com' }));
  assert.strictEqual(typo.status, 400);
  assert.match(typo.body.error.fields.email, /gmail/);

  for (const n of [1, 2, 3, 4]) {
    const r = await api('POST', '/api/auth/register', userBody(n, n === 4 ? { role: 'admin' } : {}));
    assert.strictEqual(r.status, 201, JSON.stringify(r.body));
    tokens[n] = r.body.token; ids[n] = r.body.user._id;
    assert.strictEqual(r.body.user.role, 'user');        // role cannot be self-assigned
    assert.strictEqual(r.body.user.password, undefined); // never returned
  }
  assert.strictEqual((await api('POST', '/api/auth/register', userBody(1))).status, 409);

  assert.strictEqual((await api('POST', '/api/auth/login', { email: userBody(1).email, password: 'wrong' })).status, 401);
  assert.strictEqual((await api('POST', '/api/auth/login', { email: { $gt: '' }, password: 'x' })).status, 400); // NoSQL injection blocked
  const ok = await api('POST', '/api/auth/login', { email: userBody(1).email, password: 'Passw0rd!123' });
  assert.strictEqual(ok.status, 200);
  assert.strictEqual((await api('GET', '/api/auth/me', null, ok.body.token)).body.user.email, userBody(1).email);
  assert.strictEqual((await api('GET', '/api/auth/me')).status, 401);

  await mongoose.model('User').updateOne({ _id: ids[4] }, { role: 'admin' }); // promote user 4 to admin
});

test('reports: create, admin-only review, approval creates hazard + notification', { skip }, async () => {
  const body = { latitude: 24.0889, longitude: 32.8998, reportedHazardType: 'pothole', severityLevel: 'high', description: 'Big pothole' };
  assert.strictEqual((await api('POST', '/api/reports', body)).status, 401);
  assert.strictEqual((await api('POST', '/api/reports', { ...body, latitude: 200 }, tokens[1])).status, 400);
  const created = await api('POST', '/api/reports', body, tokens[1]);
  assert.strictEqual(created.status, 201);
  ids.report = created.body.report._id;

  assert.strictEqual((await api('PATCH', `/api/reports/${ids.report}/review`, { decision: 'approved' }, tokens[2])).status, 403);
  assert.strictEqual((await api('GET', `/api/reports/${ids.report}`, null, tokens[2])).status, 404); // not the owner
  assert.strictEqual((await api('GET', `/api/reports/${ids.report}`, null, tokens[1])).status, 200);

  const rev = await api('PATCH', `/api/reports/${ids.report}/review`, { decision: 'approved' }, tokens[4]);
  assert.strictEqual(rev.status, 200, JSON.stringify(rev.body));
  assert.strictEqual(rev.body.hazard.hazardStatus, 'active');
  ids.hazard = rev.body.hazard._id;
  assert.strictEqual((await api('PATCH', `/api/reports/${ids.report}/review`, { decision: 'rejected' }, tokens[4])).status, 409);

  const mine = await api('GET', '/api/reports/mine', null, tokens[1]);
  assert.strictEqual(mine.body.reports[0].reportStatus, 'approved');
  const notes = await api('GET', '/api/notifications', null, tokens[1]);
  assert.strictEqual(notes.body.unreadCount, 1);
  assert.strictEqual(notes.body.notifications[0].type, 'report_approved');
  assert.strictEqual((await api('PATCH', `/api/notifications/${notes.body.notifications[0].id}/read`, null, tokens[1])).status, 200);
  assert.strictEqual((await api('GET', '/api/notifications?unread=true', null, tokens[1])).body.notifications.length, 0);
});

test('hazards: nearby, verify once, admin severity', { skip }, async () => {
  const near = await api('GET', '/api/hazards/nearby?lat=24.0890&lng=32.8999&radius=200', null, tokens[2]);
  assert.strictEqual(near.body.count, 1);
  assert.strictEqual((await api('GET', '/api/hazards/nearby?lat=24.2&lng=32.9&radius=200', null, tokens[2])).body.count, 0);
  assert.strictEqual((await api('GET', '/api/hazards/nearby?lat=abc&lng=1', null, tokens[2])).status, 400);

  const v = await api('POST', `/api/hazards/${ids.hazard}/verify`, { choice: 'confirm' }, tokens[2]);
  assert.strictEqual(v.status, 201);
  assert.strictEqual(v.body.hazard.confirmationCount, 1);
  assert.strictEqual((await api('POST', `/api/hazards/${ids.hazard}/verify`, { choice: 'confirm' }, tokens[2])).status, 409);
  assert.strictEqual((await api('POST', `/api/hazards/${ids.hazard}/verify`, { choice: 'maybe' }, tokens[3])).status, 400);

  assert.strictEqual((await api('PATCH', `/api/hazards/${ids.hazard}`, { severityLevel: 'critical' }, tokens[2])).status, 403);
  const sev = await api('PATCH', `/api/hazards/${ids.hazard}`, { severityLevel: 'critical' }, tokens[4]);
  assert.strictEqual(sev.body.hazard.severityLevel, 'critical');
  assert.strictEqual((await api('DELETE', `/api/hazards/${ids.hazard}`, null, tokens[4])).status, 409); // not resolved yet
});

test('resolution request -> approve -> hazard resolved, notified, removable', { skip }, async () => {
  const bad = await api('POST', '/api/resolution-requests', { hazardId: ids.hazard, description: 'ok' }, tokens[3]);
  assert.strictEqual(bad.status, 400); // description too short
  const r = await api('POST', '/api/resolution-requests', { hazardId: ids.hazard, description: 'It was repaired today' }, tokens[3]);
  assert.strictEqual(r.status, 201);
  assert.strictEqual((await api('POST', '/api/resolution-requests', { hazardId: ids.hazard, description: 'It was repaired today' }, tokens[3])).status, 409);

  assert.strictEqual((await api('PATCH', `/api/resolution-requests/${r.body.request._id}/review`, { decision: 'rejected' }, tokens[4])).status, 400); // comment required
  const ok = await api('PATCH', `/api/resolution-requests/${r.body.request._id}/review`, { decision: 'approved', adminComment: 'Verified' }, tokens[4]);
  assert.strictEqual(ok.status, 200, JSON.stringify(ok.body));
  assert.strictEqual((await api('GET', `/api/hazards/${ids.hazard}`, null, tokens[1])).body.hazard.hazardStatus, 'resolved');
  // reporter (1), voter (2) and requester (3) all got "hazard_resolved"
  for (const n of [1, 2, 3]) {
    const list = (await api('GET', '/api/notifications', null, tokens[n])).body.notifications;
    assert.ok(list.some((x) => x.type === 'hazard_resolved'), `user ${n} should be notified`);
  }
  assert.strictEqual((await api('DELETE', `/api/hazards/${ids.hazard}`, null, tokens[4])).status, 200);
  assert.strictEqual((await api('GET', `/api/hazards/${ids.hazard}`, null, tokens[4])).status, 404);
});

test('posts: moderation, feed visibility, one reaction per user', { skip }, async () => {
  assert.strictEqual((await api('POST', '/api/posts', {}, tokens[1])).status, 400); // no content
  const p = await api('POST', '/api/posts', { content: 'Careful near the bridge', postType: 'hazard_alert' }, tokens[1]);
  assert.strictEqual(p.status, 201);
  const pid = p.body.post._id;
  assert.strictEqual(p.body.post.status, 'pending');

  assert.strictEqual((await api('GET', '/api/posts', null, tokens[2])).body.posts.length, 0); // hidden until approved
  assert.strictEqual((await api('GET', '/api/posts', null, tokens[1])).body.posts.length, 1); // author sees it
  assert.strictEqual((await api('GET', '/api/posts/admin', null, tokens[2])).status, 403);
  assert.strictEqual((await api('GET', '/api/posts/admin', null, tokens[4])).body.posts.length, 1);
  assert.strictEqual((await api('PUT', `/api/posts/${pid}/reaction`, { reactionType: 'like' }, tokens[2])).status, 404);

  assert.strictEqual((await api('PATCH', `/api/posts/${pid}/review`, { decision: 'approved' }, tokens[4])).status, 200);
  assert.strictEqual((await api('PUT', `/api/posts/${pid}/reaction`, { reactionType: 'like' }, tokens[2])).status, 200);
  assert.strictEqual((await api('PUT', `/api/posts/${pid}/reaction`, { reactionType: 'love' }, tokens[2])).status, 200); // replaces
  await api('PUT', `/api/posts/${pid}/reaction`, { reactionType: 'helpful' }, tokens[3]);
  const feed = (await api('GET', '/api/posts', null, tokens[2])).body.posts[0];
  assert.deepStrictEqual(feed.reactions, { love: 1, helpful: 1 });
  assert.strictEqual(feed.myReaction, 'love');
  assert.strictEqual((await api('PUT', `/api/posts/${pid}/reaction`, { reactionType: 'wow' }, tokens[2])).status, 400);
});

test('AI detection: session, merge nearby, discard low confidence', { skip }, async () => {
  const s = await api('POST', '/api/detection/sessions', { deviceName: 'Dashcam-01' }, tokens[1]);
  assert.strictEqual(s.status, 201);
  assert.strictEqual((await api('POST', '/api/detection/sessions', { deviceName: 'Dashcam-01' }, tokens[1])).status, 409);
  const sid = s.body.session._id;
  const det = { latitude: 24.1, longitude: 32.9, detectedHazardType: 'crack', confidenceScore: 0.95, estimatedSeverity: 'medium', modelName: 'yolo-v1', distanceFromVehicle: 20 };

  const a = await api('POST', `/api/detection/sessions/${sid}/detections`, det, tokens[1]);
  assert.strictEqual(a.status, 201, JSON.stringify(a.body));
  assert.strictEqual(a.body.hazard.hazardStatus, 'active');   // >= 0.9 -> auto active
  assert.strictEqual(a.body.hazardCreated, true);

  const b = await api('POST', `/api/detection/sessions/${sid}/detections`, { ...det, latitude: 24.10005 }, tokens[1]);
  assert.strictEqual(b.body.hazardCreated, false);            // ~5m away, same type -> merged
  assert.strictEqual(b.body.hazard._id, a.body.hazard._id);

  const low = await api('POST', `/api/detection/sessions/${sid}/detections`, { ...det, confidenceScore: 0.3 }, tokens[1]);
  assert.strictEqual(low.body.detection.status, 'discarded');
  assert.strictEqual((await api('POST', `/api/detection/sessions/${sid}/detections`, { ...det, confidenceScore: 3 }, tokens[1])).status, 400);
  assert.strictEqual((await api('POST', `/api/detection/sessions/${sid}/detections`, det, tokens[2])).status, 404); // not my session

  const end = await api('PATCH', `/api/detection/sessions/${sid}/end`, {}, tokens[1]);
  assert.strictEqual(end.body.session.sessionStatus, 'completed');
  assert.strictEqual((await api('POST', `/api/detection/sessions/${sid}/detections`, det, tokens[1])).status, 409);
});

test('user routes: save with hazards, list, delete', { skip }, async () => {
  const hz = (await api('GET', '/api/hazards/nearby?lat=24.1&lng=32.9', null, tokens[1])).body.hazards[0]._id;
  const body = { originLatitude: 24.08, originLongitude: 32.89, destinationLatitude: 24.1, destinationLongitude: 32.9, routeDistance: 2500, estimatedDuration: 600, hazards: [hz] };
  assert.strictEqual((await api('POST', '/api/user-routes', { ...body, hazards: ['nope'] }, tokens[1])).status, 400);
  assert.strictEqual((await api('POST', '/api/user-routes', { ...body, destinationLatitude: 24.08, destinationLongitude: 32.89 }, tokens[1])).status, 400);
  const r = await api('POST', '/api/user-routes', body, tokens[1]);
  assert.strictEqual(r.status, 201);
  const list = await api('GET', '/api/user-routes/mine', null, tokens[1]);
  assert.strictEqual(list.body.routes[0].hazards[0].hazardType, 'crack');
  assert.strictEqual((await api('DELETE', `/api/user-routes/${r.body.route._id}`, null, tokens[2])).status, 404);
  assert.strictEqual((await api('DELETE', `/api/user-routes/${r.body.route._id}`, null, tokens[1])).status, 200);
});
