const test = require('node:test');
const assert = require('node:assert');
const M = require('../models');
const V = require('../utils/validators');

const errorsOf = async (doc) => {
  try { await doc.validate(); return {}; } catch (e) { return e.errors || {}; }
};
const yearsAgo = (n) => { const d = new Date(); d.setFullYear(d.getFullYear() - n); d.setDate(d.getDate() - 2); return d; };
const validUser = (o = {}) => new M.User({
  username: 'test_user', password: 'Passw0rd!123', email: 'test.user99@gmail.com',
  phoneNumber: '+201012345678', fullName: 'Test User', dateOfBirth: yearsAgo(25), ...o,
});

test('valid user passes and phone is normalized', async () => {
  const u = validUser();
  assert.deepStrictEqual(await errorsOf(u), {});
  assert.strictEqual(u.phoneNumber, '01012345678');
});

test('age must be > 16 years old', async () => {
  const exactly16Today = new Date();
  exactly16Today.setFullYear(exactly16Today.getFullYear() - 16);
  assert.ok((await errorsOf(validUser({ dateOfBirth: yearsAgo(15) }))).dateOfBirth);
  assert.ok((await errorsOf(validUser({ dateOfBirth: exactly16Today }))).dateOfBirth);
  assert.deepStrictEqual(await errorsOf(validUser({ dateOfBirth: yearsAgo(16) })), {});
  assert.deepStrictEqual(await errorsOf(validUser({ dateOfBirth: yearsAgo(17) })), {});
  assert.ok((await errorsOf(validUser({ dateOfBirth: new Date(Date.now() + 86400000) }))).dateOfBirth);
  assert.ok((await errorsOf(validUser({ dateOfBirth: yearsAgo(120) }))).dateOfBirth);
});

test('email rules (format, gmail rules, typos)', async () => {
  for (const bad of ['abc', 'a@b', 'ahmed@gmial.com', 'ab@gmail.com', 'ahmed..x@gmail.com', '.ahmed12@gmail.com']) {
    assert.ok((await errorsOf(validUser({ email: bad }))).email, `should reject ${bad}`);
  }
  for (const ok of ['ahmed.hassan98@gmail.com', 'userabc+tag123@gmail.com', 'a@company.com']) {
    assert.deepStrictEqual((await errorsOf(validUser({ email: ok }))).email, undefined, `should accept ${ok}`);
  }
});

test('phone must be an Egyptian mobile', async () => {
  for (const bad of ['0123', '01312345678', '0212345678', 'abc']) {
    assert.ok((await errorsOf(validUser({ phoneNumber: bad }))).phoneNumber, `should reject ${bad}`);
  }
  assert.strictEqual(V.normalizePhone('1012345678'), '01012345678');
});

test('password strength', () => {
  assert.ok(V.passwordError('short1A'));
  assert.ok(V.passwordError('alllowercase1'));
  assert.ok(V.passwordError('NoDigitsHere'));
  assert.strictEqual(V.passwordError('Passw0rd!123'), null);
});

test('username and full name', async () => {
  assert.ok((await errorsOf(validUser({ username: 'a b' }))).username);
  assert.ok((await errorsOf(validUser({ fullName: 'John123' }))).fullName);
  assert.deepStrictEqual((await errorsOf(validUser({ fullName: 'أحمد حسن' }))).fullName, undefined);
});

test('hazard coordinates and geo point', async () => {
  const bad = new M.Hazard({ hazardType: 'pothole', latitude: 95, longitude: 10 });
  assert.ok((await errorsOf(bad)).latitude);
  const ok = new M.Hazard({ hazardType: 'pothole', latitude: 24.08, longitude: 32.89 });
  assert.deepStrictEqual(await errorsOf(ok), {});
  assert.deepStrictEqual(ok.location.coordinates, [32.89, 24.08]); // [lng, lat]
});

test('detection confidence must be 0..1', async () => {
  const id = new (require('mongoose').Types.ObjectId)();
  const d = new M.Detection({ session: id, latitude: 1, longitude: 1, detectedHazardType: 'pothole', confidenceScore: 1.5, modelName: 'm' });
  assert.ok((await errorsOf(d)).confidenceScore);
});

test('resolution request review rules', async () => {
  const id = new (require('mongoose').Types.ObjectId)();
  const base = { user: id, hazard: id, description: 'fixed already' };
  assert.deepStrictEqual(await errorsOf(new M.ResolutionRequest(base)), {});
  const e = await errorsOf(new M.ResolutionRequest({ ...base, status: 'rejected' }));
  assert.ok(e.reviewedBy && e.reviewDate && e.adminComment);
});

test('post needs content or media, and media consistency', async () => {
  const id = new (require('mongoose').Types.ObjectId)();
  assert.ok((await errorsOf(new M.Post({ user: id }))).content);
  assert.ok((await errorsOf(new M.Post({ user: id, mediaUrl: 'https://x.com/a.jpg' }))).mediaType);
  assert.deepStrictEqual(await errorsOf(new M.Post({ user: id, content: 'hi' })), {});
});

test('route origin must differ from destination; session end after start', async () => {
  const id = new (require('mongoose').Types.ObjectId)();
  const r = new M.UserRoute({ user: id, originLatitude: 1, originLongitude: 1, destinationLatitude: 1, destinationLongitude: 1 });
  assert.ok((await errorsOf(r)).destinationLatitude);
  const s = new M.DetectionSession({ user: id, deviceName: 'd', startTime: new Date(), endTime: new Date(Date.now() - 1000) });
  assert.ok((await errorsOf(s)).endTime);
});

test('mobile app schema extensions validate cleanly', async () => {
  const u = validUser({ city: 'Aswan', favoriteHazards: [], settings: { nearbyHazardAlerts: true, lowDataMode: true } });
  assert.deepStrictEqual(await errorsOf(u), {});
  assert.strictEqual(u.city, 'Aswan');
  assert.strictEqual(u.settings.lowDataMode, true);
  assert.strictEqual(u.settings.visionDetection, true);

  const faq = new M.Faq({ question: 'How does it work?', answer: 'Using AI + sensors.', order: 1 });
  assert.deepStrictEqual(await errorsOf(faq), {});

  const note = new M.Notification({
    type: 'milestone',
    title: 'New milestone',
    message: 'Your reports helped 500 drivers.',
    detailedBody: 'Full milestone details',
    severityLabel: 'DRIVER IMPACT',
  });
  assert.deepStrictEqual(await errorsOf(note), {});
});
