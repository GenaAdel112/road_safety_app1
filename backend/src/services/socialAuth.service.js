const { httpError } = require('../utils/http');

async function fetchWithTimeoutAndRetry(url, options = {}, { timeoutMs = 8000, retries = 1 } = {}) {
  let lastErr;
  for (let attempt = 0; attempt <= retries; attempt++) {
    try {
      const res = await fetch(url, {
        ...options,
        signal: AbortSignal.timeout(timeoutMs),
      });
      if (res.status >= 500 && attempt < retries) {
        continue;
      }
      return res;
    } catch (err) {
      lastErr = err;
      if (attempt === retries) break;
    }
  }
  throw lastErr || httpError(504, 'External authentication service timed out.');
}

/**
 * Verifies Google OAuth idToken or accessToken directly with Google's servers
 * to guarantee the account and email are authentic and verified.
 */
async function verifyGoogleToken({ idToken, accessToken }) {
  if (!idToken && !accessToken) {
    throw httpError(400, 'Google verification token is required. Please sign in again.');
  }

  if (idToken) {
    const res = await fetchWithTimeoutAndRetry(
      `https://oauth2.googleapis.com/tokeninfo?id_token=${encodeURIComponent(idToken)}`
    );
    if (!res.ok) {
      throw httpError(401, 'Google account verification failed. Please try signing in again.');
    }
    const data = await res.json();
    const verified = data.email_verified === true || data.email_verified === 'true';
    if (!data.email || !verified) {
      throw httpError(403, 'Your Google email address is not verified.');
    }
    return {
      providerId: String(data.sub || ''),
      email: String(data.email).toLowerCase().trim(),
      fullName: String(data.name || data.email.split('@')[0]).trim(),
      picture: typeof data.picture === 'string' ? data.picture : undefined,
      emailVerified: true,
    };
  }

  const res = await fetchWithTimeoutAndRetry('https://www.googleapis.com/oauth2/v3/userinfo', {
    headers: { Authorization: `Bearer ${accessToken}` },
  });
  if (!res.ok) {
    throw httpError(401, 'Google access token is invalid or expired.');
  }
  const data = await res.json();
  const verified = data.email_verified === true || data.email_verified === 'true';
  if (!data.email || !verified) {
    throw httpError(403, 'Your Google email address is not verified.');
  }
  return {
    providerId: String(data.sub || ''),
    email: String(data.email).toLowerCase().trim(),
    fullName: String(data.name || data.email.split('@')[0]).trim(),
    picture: typeof data.picture === 'string' ? data.picture : undefined,
    emailVerified: true,
  };
}

/**
 * Verifies Facebook OAuth accessToken via Facebook Graph API so spoofed
 * client payloads or unverified placeholder emails cannot log in.
 */
async function verifyFacebookToken({ accessToken }) {
  if (!accessToken) {
    throw httpError(400, 'Facebook access token is required. Please sign in again.');
  }

  const appId = (process.env.FACEBOOK_APP_ID || '').trim();
  const appSecret = (process.env.FACEBOOK_APP_SECRET || '').trim();
  if (appId && appSecret) {
    const debugRes = await fetchWithTimeoutAndRetry(
      `https://graph.facebook.com/debug_token?input_token=${encodeURIComponent(accessToken)}&access_token=${encodeURIComponent(`${appId}|${appSecret}`)}`
    );
    if (!debugRes.ok) {
      throw httpError(401, 'Facebook token validation failed.');
    }
    const debugJson = await debugRes.json();
    const tokenData = debugJson?.data;
    if (!tokenData?.is_valid || (tokenData.app_id && String(tokenData.app_id) !== appId)) {
      throw httpError(401, 'Invalid Facebook login session for this app.');
    }
  }

  const res = await fetchWithTimeoutAndRetry(
    `https://graph.facebook.com/me?fields=id,name,email,picture.type(large)&access_token=${encodeURIComponent(accessToken)}`
  );
  if (!res.ok) {
    throw httpError(401, 'Facebook account verification failed. Please sign in again.');
  }
  const data = await res.json();
  if (!data.id) {
    throw httpError(401, 'Could not verify Facebook user identity.');
  }
  if (!data.email || String(data.email).endsWith('.local')) {
    throw httpError(
      403,
      'Your Facebook account must have a verified email address to sign in.'
    );
  }
  return {
    providerId: String(data.id),
    email: String(data.email).toLowerCase().trim(),
    fullName: String(data.name || data.email.split('@')[0]).trim(),
    picture: data.picture?.data?.url,
    emailVerified: true,
  };
}

async function verifySocialCredentials({ provider, idToken, accessToken }) {
  if (provider === 'google') {
    return verifyGoogleToken({ idToken, accessToken });
  }
  if (provider === 'facebook') {
    return verifyFacebookToken({ accessToken });
  }
  throw httpError(400, 'provider must be google or facebook');
}

module.exports = { verifySocialCredentials, verifyGoogleToken, verifyFacebookToken };
