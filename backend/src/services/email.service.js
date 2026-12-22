const tls = require('tls');
const { httpError } = require('../utils/http');

function readSmtpResponse(socket) {
  return new Promise((resolve, reject) => {
    let buffer = '';
    const onData = (chunk) => {
      buffer += chunk.toString('utf8');
      const lines = buffer.split(/\r?\n/);
      // Last line is complete when buffer ends with \n and the last non-empty line has space after 3-digit code
      if (!buffer.endsWith('\n')) return;
      const nonEmpty = lines.filter((l) => l.length > 0);
      if (!nonEmpty.length) return;
      const last = nonEmpty[nonEmpty.length - 1];
      if (/^\d{3} /.test(last)) {
        cleanup();
        resolve({ code: parseInt(last.slice(0, 3), 10), text: buffer.trim() });
      }
    };
    const onErr = (err) => { cleanup(); reject(err); };
    const onClose = () => { cleanup(); reject(new Error('SMTP connection closed unexpectedly')); };
    const cleanup = () => {
      socket.off('data', onData);
      socket.off('error', onErr);
      socket.off('close', onClose);
    };
    socket.on('data', onData);
    socket.on('error', onErr);
    socket.on('close', onClose);
  });
}

async function sendCmd(socket, cmd, expectedCodes) {
  if (cmd !== null) {
    socket.write(`${cmd}\r\n`);
  }
  const res = await readSmtpResponse(socket);
  if (!expectedCodes.includes(res.code)) {
    throw new Error(`SMTP error (${res.code}): ${res.text}`);
  }
  return res;
}

/**
 * Sends an email via SMTPS (TLS on port 465, e.g. Gmail App Password) with zero external packages.
 */
async function sendMail({ to, subject, text, html }) {
  const host = process.env.SMTP_HOST || 'smtp.gmail.com';
  const port = Number(process.env.SMTP_PORT || 465);
  const user = (process.env.SMTP_USER || process.env.EMAIL_USER || '').trim();
  const pass = (process.env.SMTP_PASS || process.env.EMAIL_PASS || '').replace(/\s+/g, '').trim();

  if (!user || !pass) {
    throw httpError(
      503,
      'Email OTP service is not configured on the server (missing EMAIL_USER or EMAIL_PASS in Vercel env vars).',
      { code: 'EMAIL_NOT_CONFIGURED' }
    );
  }

  let socket;
  try {
    socket = await new Promise((resolve, reject) => {
      const s = tls.connect({ host, port, servername: host, rejectUnauthorized: true }, () => resolve(s));
      s.setTimeout(12000, () => {
        s.destroy(new Error('SMTP connection timed out'));
      });
      s.once('error', reject);
    });

    await sendCmd(socket, null, [220]);
    await sendCmd(socket, 'EHLO roadsafety.app', [250]);
    await sendCmd(socket, 'AUTH LOGIN', [334]);
    await sendCmd(socket, Buffer.from(user).toString('base64'), [334]);
    await sendCmd(socket, Buffer.from(pass).toString('base64'), [235]);
    await sendCmd(socket, `MAIL FROM:<${user}>`, [250]);
    await sendCmd(socket, `RCPT TO:<${to}>`, [250, 251]);
    await sendCmd(socket, 'DATA', [354]);

    const boundary = `rs_${Date.now()}_${Math.random().toString(16).slice(2)}`;
    const safeHtml = (html || text).replace(/^\./gm, '..');
    const safeText = (text || '').replace(/^\./gm, '..');
    const payload = [
      `From: "RoadSafety" <${user}>`,
      `To: <${to}>`,
      `Subject: ${subject}`,
      'MIME-Version: 1.0',
      `Content-Type: multipart/alternative; boundary="${boundary}"`,
      '',
      `--${boundary}`,
      'Content-Type: text/plain; charset=UTF-8',
      '',
      safeText,
      '',
      `--${boundary}`,
      'Content-Type: text/html; charset=UTF-8',
      '',
      safeHtml,
      '',
      `--${boundary}--`,
      '.',
    ].join('\r\n');

    await sendCmd(socket, payload, [250]);
    await sendCmd(socket, 'QUIT', [221]).catch(() => {});
  } catch (err) {
    console.error('sendMail SMTP error:', err && err.message ? err.message : err);
    if (err && err.status) throw err;
    const rawMsg = String((err && err.message) || 'Unknown SMTP error');
    const codeMatch = rawMsg.match(/SMTP error \((\d{3})\)/);
    const reason = codeMatch ? `SMTP ${codeMatch[1]}` : (rawMsg.includes('timed out') ? 'timeout' : 'connection error');
    throw httpError(
      502,
      `Could not send verification email (${reason}). Please verify EMAIL_USER/EMAIL_PASS on Vercel.`,
      { code: 'EMAIL_SEND_FAILED' }
    );
  } finally {
    if (socket) socket.destroy();
  }
}

async function sendOtpEmail({ to, fullName, otp, expiresMinutes = 15 }) {
  const safeName = (fullName || 'Driver').replace(/[<>&"]/g, '');
  const subject = 'RoadSafety — Password Reset Verification Code';
  const text =
    `Hello ${safeName},\n\n` +
    `Your RoadSafety password reset code is: ${otp}\n\n` +
    `This code expires in ${expiresMinutes} minutes. If you did not request a password reset, please ignore this email.\n\n` +
    `— RoadSafety Team`;

  const html = `
  <div style="font-family:Arial,sans-serif;max-width:520px;margin:0 auto;padding:24px;background:#ffffff;border:1px solid #e5e7eb;border-radius:14px;">
    <h2 style="margin:0 0 12px;color:#111827;">Road<span style="color:#EAB308;">Safety</span></h2>
    <p style="color:#374151;font-size:15px;line-height:1.5;">Hello <strong>${safeName}</strong>,</p>
    <p style="color:#374151;font-size:15px;line-height:1.5;">Use the 6-digit verification code below to reset your password:</p>
    <div style="margin:22px 0;padding:16px;background:#FEF9C3;border:1px solid #FACC15;border-radius:12px;text-align:center;">
      <span style="font-size:32px;font-weight:700;letter-spacing:8px;color:#111827;">${otp}</span>
    </div>
    <p style="color:#6B7280;font-size:13px;">This code expires in <strong>${expiresMinutes} minutes</strong>. Never share this code with anyone.</p>
  </div>`;

  await sendMail({ to, subject, text, html });
}

module.exports = { sendMail, sendOtpEmail };
