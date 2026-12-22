const mongoose = require('mongoose');
const bcrypt = require('bcryptjs');
const C = require('../config/constants');
const V = require('../utils/validators');

const userSchema = new mongoose.Schema(
  {
    username: {
      type: String, required: [true, 'Username is required'], unique: true, trim: true, lowercase: true,
      minlength: [3, 'Username must be at least 3 characters'],
      maxlength: [30, 'Username must be at most 30 characters'],
      match: [/^[a-z0-9_.]+$/, 'Username can only contain letters, numbers, "_" and "."'],
    },
    password: {
      type: String,
      required: [function () { return this.authProvider === 'local'; }, 'Password is required'],
      select: false,
    },
    email: {
      type: String, required: [true, 'Email is required'], unique: true, trim: true, lowercase: true,
      validate: { validator: (v) => !V.emailError(v), message: (p) => V.emailError(p.value) },
    },
    phoneNumber: {
      type: String,
      required: [function () { return this.authProvider === 'local'; }, 'Phone number is required'],
      unique: true,
      sparse: true,
      trim: true,
      set: V.normalizePhone,
      validate: {
        validator: (v) => !v || V.isEgyptianMobile(v),
        message: 'Invalid Egyptian mobile number (e.g. 01012345678)',
      },
    },
    profileImage: { type: String, validate: V.urlValidator },
    fullName: {
      type: String, required: [true, 'Full name is required'], trim: true,
      minlength: [2, 'Full name is too short'], maxlength: [60, 'Full name is too long'],
      match: [/^[\p{L}\s'.-]+$/u, 'Full name can only contain letters and spaces'],
    },
    dateOfBirth: {
      type: Date,
      required: [function () { return this.authProvider === 'local'; }, 'Date of birth is required'],
      validate: {
        validator: (v) => !v || !V.dobError(v),
        message: (p) => V.dobError(p.value),
      },
    },
    authProvider: { type: String, enum: ['local', 'google', 'facebook'], default: 'local' },
    socialIds: {
      google: { type: String, trim: true },
      facebook: { type: String, trim: true },
    },
    emailVerified: { type: Boolean, default: false },
    activeSessionId: { type: String, select: false },
    resetOtpHash: { type: String, select: false },
    resetOtpExpiresAt: { type: Date, select: false },
    resetOtpAttempts: { type: Number, default: 0, select: false },
    resetOtpSentAt: { type: Date, select: false },
    resetTokenHash: { type: String, select: false },
    resetTokenExpiresAt: { type: Date, select: false },
    role: { type: String, enum: C.ROLES, default: 'user' },
    reputationScore: { type: Number, default: 0, min: [0, 'Reputation cannot be negative'] },
    accountStatus: { type: String, enum: C.ACCOUNT_STATUS, default: 'active' },
    lastLogin: Date,

    // EXTENSIONS for mobile app (not in ERD image)
    city: { type: String, trim: true, maxlength: 80, default: 'Aswan' },
    favoriteHazards: [{ type: mongoose.Schema.Types.ObjectId, ref: 'Hazard' }],
    settings: {
      nearbyHazardAlerts: { type: Boolean, default: true },
      visionDetection: { type: Boolean, default: true },
      motionVerification: { type: Boolean, default: true },
      lowDataMode: { type: Boolean, default: false },
      anonymizeHazardReports: { type: Boolean, default: true },
      showVerifiedBadge: { type: Boolean, default: true },
      locationHistory: { type: Boolean, default: true },
    },
    deviceTokens: [{ type: String, trim: true }], // For future FCM push notifications (Android/iOS)
  },
  { timestamps: { createdAt: 'registrationDate', updatedAt: 'updatedAt' } }
);

// validate password strength on the plain text, then hash it
userSchema.pre('save', async function () {
  if (!this.isModified('password') || !this.password) return;
  const msg = V.passwordError(this.password);
  if (msg) {
    const err = new mongoose.Error.ValidationError(this);
    err.addError('password', new mongoose.Error.ValidatorError({
      path: 'password', message: msg, type: 'user defined', value: '[hidden]',
    }));
    throw err;
  }
  this.password = await bcrypt.hash(this.password, 12);
});

// remember: load with .select('+password') before calling this
userSchema.methods.comparePassword = function (plain) {
  return bcrypt.compare(plain, this.password);
};

userSchema.set('toJSON', {
  transform: (doc, ret) => { delete ret.password; delete ret.__v; return ret; },
});

module.exports = mongoose.model('User', userSchema);
