const validator = require('validator');
const { MIN_DRIVING_AGE, MAX_AGE } = require('../config/constants');

/* ---------- Email ---------- */
const EMAIL_TYPOS = {
  'gmial.com': 'gmail.com', 'gmai.com': 'gmail.com', 'gamil.com': 'gmail.com',
  'gmail.con': 'gmail.com', 'gmail.co': 'gmail.com', 'gmaill.com': 'gmail.com',
  'hotmial.com': 'hotmail.com', 'hotmail.con': 'hotmail.com',
  'yaho.com': 'yahoo.com', 'yahooo.com': 'yahoo.com', 'yahoo.con': 'yahoo.com',
  'outlok.com': 'outlook.com', 'outlook.con': 'outlook.com',
};

function emailError(value) {
  if (typeof value !== 'string' || !validator.isEmail(value, { allow_utf8_local_part: false })) {
    return 'Invalid email format';
  }
  const [local, domainRaw] = value.toLowerCase().split('@');
  const domain = domainRaw;
  if (EMAIL_TYPOS[domain]) return `Did you mean @${EMAIL_TYPOS[domain]}?`;

  if (domain === 'gmail.com') {
    const base = local.split('+')[0]; // gmail ignores +tag
    // Gmail rules: 6-30 chars, letters/numbers/dots, no leading/trailing/double dots
    if (!/^(?!.*\.\.)[a-z0-9][a-z0-9.]{4,28}[a-z0-9]$/.test(base)) {
      return 'Invalid Gmail address (6-30 letters/numbers/dots, no leading, trailing or double dots)';
    }
  }

  const allowed = (process.env.ALLOWED_EMAIL_DOMAINS || '')
    .split(',').map((d) => d.trim().toLowerCase()).filter(Boolean);
  if (allowed.length && !allowed.includes(domain)) {
    return `Email domain must be one of: ${allowed.join(', ')}`;
  }
  return null;
}

/* ---------- Phone (Egypt) ---------- */
function normalizePhone(value) {
  if (typeof value !== 'string') return value;
  let v = value.replace(/[\s-]/g, '');
  if (v.startsWith('+20')) v = '0' + v.slice(3);
  else if (v.startsWith('0020')) v = '0' + v.slice(4);
  else if (/^1[0125]\d{8}$/.test(v)) v = '0' + v;
  return v;
}
const isEgyptianMobile = (v) => /^01[0125]\d{8}$/.test(v);

/* ---------- Age ---------- */
function calcAge(dob, now = new Date()) {
  let age = now.getFullYear() - dob.getFullYear();
  const m = now.getMonth() - dob.getMonth();
  if (m < 0 || (m === 0 && now.getDate() < dob.getDate())) age--;
  return age;
}
function maxAllowedDob(now = new Date()) {
  // Strictly older than MIN_DRIVING_AGE (16 years):
  // e.g., on 22/12/2026, max allowed DOB is 21/12/2010 or older.
  const cutoff = new Date(Date.UTC(now.getUTCFullYear() - MIN_DRIVING_AGE, now.getUTCMonth(), now.getUTCDate()));
  cutoff.setUTCDate(cutoff.getUTCDate() - 1);
  return cutoff;
}
function dobError(dob) {
  if (!(dob instanceof Date) || isNaN(dob)) return 'Invalid date of birth';
  const now = new Date();
  if (dob > now) return 'Date of birth cannot be in the future';
  const dobDay = new Date(Date.UTC(dob.getUTCFullYear(), dob.getUTCMonth(), dob.getUTCDate()));
  const cutoff = maxAllowedDob(now);
  if (dobDay > cutoff) {
    return `You must be older than ${MIN_DRIVING_AGE} years old to sign up`;
  }
  const age = calcAge(dob, now);
  if (age > MAX_AGE) return 'Invalid date of birth';
  return null;
}

/* ---------- Password ---------- */
function passwordError(p) {
  if (typeof p !== 'string' || p.length < 8) return 'Password must be at least 8 characters';
  if (p.length > 64) return 'Password must be at most 64 characters';
  if (!/[a-z]/.test(p)) return 'Password must contain a lowercase letter';
  if (!/[A-Z]/.test(p)) return 'Password must contain an uppercase letter';
  if (!/\d/.test(p)) return 'Password must contain a number';
  if (/\s/.test(p)) return 'Password must not contain spaces';
  return null;
}

/* ---------- URL or Base64 Image Data URI ---------- */
const isHttpUrl = (v) => {
  const s = String(v || '');
  if (/^data:image\/(png|jpeg|jpg|webp|gif);base64,[A-Za-z0-9+/=]+$/.test(s)) {
    return true;
  }
  return validator.isURL(s, { protocols: ['http', 'https'], require_protocol: true });
};
const urlValidator = { validator: isHttpUrl, message: 'Must be a valid http(s) URL or image data URI' };

/* ---------- Coordinates ---------- */
const latitudeField = () => ({
  type: Number, required: [true, 'Latitude is required'],
  min: [-90, 'Latitude must be between -90 and 90'], max: [90, 'Latitude must be between -90 and 90'],
});
const longitudeField = () => ({
  type: Number, required: [true, 'Longitude is required'],
  min: [-180, 'Longitude must be between -180 and 180'], max: [180, 'Longitude must be between -180 and 180'],
});

module.exports = {
  emailError, normalizePhone, isEgyptianMobile, calcAge, dobError,
  passwordError, urlValidator, latitudeField, longitudeField,
};
