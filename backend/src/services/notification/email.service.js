function isEnabled() {
  return process.env.ORDER_NOTIFICATIONS_ENABLED !== 'false';
}

function isConfigured() {
  return Boolean(
    (process.env.SMTP_USER || process.env.EMAIL_USER) &&
    (process.env.SMTP_PASS || process.env.EMAIL_PASS)
  );
}

async function sendEmail({ to, subject, text, html }) {
  if (!isEnabled()) {
    return {
      status: 'skipped',
      message: 'Order notifications are disabled by backend configuration.',
    };
  }
  if (!isConfigured()) {
    return {
      status: 'skipped',
      message: 'Email is not configured; add SMTP_USER/SMTP_PASS or EMAIL_USER/EMAIL_PASS.',
    };
  }
  if (!to) {
    return { status: 'skipped', message: 'No destination email is available.' };
  }

  const nodemailer = require('nodemailer');
  const user = (process.env.SMTP_USER || process.env.EMAIL_USER).trim();
  const port = Number(process.env.SMTP_PORT || process.env.EMAIL_PORT || 587);
  const host = (process.env.SMTP_HOST || process.env.EMAIL_HOST || 'smtp.gmail.com')
    .trim()
    .toLowerCase();
  const password = process.env.SMTP_PASS || process.env.EMAIL_PASS;
  const isGmail = host === 'smtp.gmail.com';
  const transporter = nodemailer.createTransport({
    host,
    port,
    secure: port === 465,
    requireTLS: isGmail && port !== 465,
    connectionTimeout: 10000,
    greetingTimeout: 10000,
    socketTimeout: 10000,
    auth: {
      user,
      pass: isGmail ? password.replace(/\s/g, '') : password,
    },
  });
  const result = await transporter.sendMail({
    from: process.env.SMTP_FROM || process.env.EMAIL_FROM || user,
    to,
    subject,
    text,
    html,
  });

  return { status: 'sent', messageId: result.messageId };
}

module.exports = { sendEmail, isConfigured, isEnabled };
