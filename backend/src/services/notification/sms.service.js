function isConfigured() {
  return Boolean(
    process.env.TWILIO_ACCOUNT_SID &&
    process.env.TWILIO_AUTH_TOKEN &&
    (process.env.TWILIO_FROM_NUMBER || process.env.TWILIO_PHONE_NUMBER)
  );
}

function isEnabled() {
  return process.env.ORDER_NOTIFICATIONS_ENABLED !== 'false';
}

function normalizePhoneNumber(phone) {
  const value = String(phone || '').trim();
  const digits = value.replace(/\D/g, '');
  if (/^\+[1-9]\d{7,14}$/.test(value)) return value;
  if (/^[6-9]\d{9}$/.test(digits)) return `+91${digits}`;
  if (/^91[6-9]\d{9}$/.test(digits)) return `+${digits}`;
  throw new Error('Phone number must be a valid international number.');
}

async function sendSms({ to, message }) {
  if (!isEnabled()) {
    return {
      status: 'skipped',
      message: 'Order notifications are disabled by backend configuration.',
    };
  }
  if (!isConfigured()) {
    return {
      status: 'skipped',
      message: 'Twilio is not configured; add the TWILIO_* settings to enable SMS.',
    };
  }
  if (!to) {
    return { status: 'skipped', message: 'No destination phone number is available.' };
  }

  const normalizedTo = normalizePhoneNumber(to);
  const accountSid = process.env.TWILIO_ACCOUNT_SID;
  const credentials = Buffer.from(`${accountSid}:${process.env.TWILIO_AUTH_TOKEN}`).toString(
    'base64'
  );
  let response;
  try {
    response = await fetch(
      `https://api.twilio.com/2010-04-01/Accounts/${accountSid}/Messages.json`,
      {
        method: 'POST',
        headers: {
          Authorization: `Basic ${credentials}`,
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        signal: AbortSignal.timeout(10000),
        body: new URLSearchParams({
          To: normalizedTo,
          From: process.env.TWILIO_FROM_NUMBER || process.env.TWILIO_PHONE_NUMBER,
          Body: message,
        }),
      }
    );
  } catch (cause) {
    const error = new Error('Could not connect to Twilio.');
    error.code = cause.code || cause.name;
    throw error;
  }

  let result;
  try {
    result = await response.json();
  } catch {
    const error = new Error('Twilio returned an invalid response.');
    error.code = 'INVALID_RESPONSE';
    error.statusCode = response.status;
    throw error;
  }
  if (!result || typeof result !== 'object') {
    const error = new Error('Twilio returned an invalid response.');
    error.code = 'INVALID_RESPONSE';
    error.statusCode = response.status;
    throw error;
  }
  if (!response.ok) {
    const error = new Error(result.message || `Twilio request failed (${response.status}).`);
    error.code = result.code;
    error.statusCode = response.status;
    throw error;
  }
  if (typeof result.sid !== 'string' || !result.sid.startsWith('SM')) {
    throw new Error('Twilio did not confirm the SMS delivery request.');
  }
  return { status: 'sent', messageId: result.sid };
}

module.exports = { sendSms, isConfigured, isEnabled, normalizePhoneNumber };
