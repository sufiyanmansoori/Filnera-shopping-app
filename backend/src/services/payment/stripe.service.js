const crypto = require('crypto');
const AppError = require('../../exceptions/AppError');

const STRIPE_API = 'https://api.stripe.com/v1';

function isStripeConfigured() {
  const returnUrl = process.env.STRIPE_RETURN_URL;
  let validReturnUrl = false;
  if (returnUrl) {
    try {
      const url = new URL(returnUrl);
      validReturnUrl =
        ['https:', 'http:'].includes(url.protocol) &&
        (url.protocol === 'https:' ||
          ['localhost', '127.0.0.1'].includes(url.hostname));
    } catch {
      validReturnUrl = false;
    }
  }
  return (
    /^sk_(test|live)_[A-Za-z0-9_]+$/.test(process.env.STRIPE_SECRET_KEY || '') &&
    /^whsec_[A-Za-z0-9_]+$/.test(process.env.STRIPE_WEBHOOK_SECRET || '') &&
    validReturnUrl
  );
}

function stripeConfiguration() {
  const secretKey = process.env.STRIPE_SECRET_KEY;
  const webhookSecret = process.env.STRIPE_WEBHOOK_SECRET;
  const returnUrl = process.env.STRIPE_RETURN_URL;
  if (
    !/^sk_(test|live)_[A-Za-z0-9_]+$/.test(secretKey || '') ||
    !/^whsec_[A-Za-z0-9_]+$/.test(webhookSecret || '') ||
    !returnUrl
  ) {
    throw new AppError(
      'Stripe is not configured. Set STRIPE_SECRET_KEY, STRIPE_WEBHOOK_SECRET, and STRIPE_RETURN_URL in backend/.env.',
      503,
    );
  }

  let url;
  try {
    url = new URL(returnUrl);
  } catch {
    throw new AppError('STRIPE_RETURN_URL must be a valid app URL.', 503);
  }
  if (
    !['https:', 'http:'].includes(url.protocol) ||
    (url.protocol === 'http:' &&
      !['localhost', '127.0.0.1'].includes(url.hostname))
  ) {
    throw new AppError(
      'STRIPE_RETURN_URL must use HTTPS except for localhost development.',
      503,
    );
  }

  return { secretKey, webhookSecret, returnOrigin: url.origin };
}

async function stripeRequest(path, { method = 'POST', params } = {}) {
  const { secretKey } = stripeConfiguration();
  let response;
  try {
    response = await fetch(`${STRIPE_API}${path}`, {
      method,
      headers: {
        Authorization: `Bearer ${secretKey}`,
        ...(params
          ? { 'Content-Type': 'application/x-www-form-urlencoded' }
          : {}),
      },
      ...(params ? { body: params.toString() } : {}),
      signal: AbortSignal.timeout(15000),
    });
  } catch (error) {
    console.error('Stripe API request failed:', error.message);
    throw new AppError('Could not connect to Stripe. Please try again.', 502);
  }

  let result;
  try {
    result = await response.json();
  } catch (error) {
    console.error('Stripe returned an invalid response:', error.message);
    throw new AppError('Stripe returned an invalid response.', 502);
  }
  if (!response.ok) {
    const message = result?.error?.message;
    console.error(
      `Stripe API returned HTTP ${response.status}:`,
      result?.error?.code || 'unknown provider error',
    );
    throw new AppError(
      typeof message === 'string'
        ? `Stripe could not complete the request: ${message}`
        : 'Stripe could not complete the request. Check the Stripe account configuration.',
      502,
    );
  }
  return result;
}

async function createCheckoutSession(order) {
  const { returnOrigin } = stripeConfiguration();
  const params = new URLSearchParams({
    mode: 'payment',
    client_reference_id: order.id,
    success_url:
      `${returnOrigin}/#/payment-result?session_id={CHECKOUT_SESSION_ID}` +
      `&order_id=${encodeURIComponent(order.id)}`,
    cancel_url:
      `${returnOrigin}/#/payment-result?cancelled=true` +
      `&order_id=${encodeURIComponent(order.id)}`,
    'metadata[order_id]': order.id,
    'metadata[user_id]': order.userId,
    'metadata[order_number]': order.orderNumber,
    'payment_intent_data[metadata][order_id]': order.id,
    'payment_intent_data[metadata][user_id]': order.userId,
  });

  order.items.forEach((item, index) => {
    const prefix = `line_items[${index}]`;
    params.set(`${prefix}[quantity]`, String(item.quantity));
    params.set(`${prefix}[price_data][currency]`, 'inr');
    params.set(
      `${prefix}[price_data][unit_amount]`,
      String(Math.round(Number(item.unitPrice) * 100)),
    );
    params.set(
      `${prefix}[price_data][product_data][name]`,
      String(item.productName).slice(0, 200),
    );
  });

  const session = await stripeRequest('/checkout/sessions', { params });
  if (
    typeof session.id !== 'string' ||
    typeof session.url !== 'string' ||
    session.client_reference_id !== order.id
  ) {
    throw new AppError('Stripe returned an invalid checkout session.', 502);
  }
  return session;
}

function retrieveCheckoutSession(sessionId) {
  if (
    typeof sessionId !== 'string' ||
    !/^cs_(test|live)_[A-Za-z0-9_]+$/.test(sessionId)
  ) {
    throw new AppError('A valid Stripe checkout session is required.', 400);
  }
  return stripeRequest(`/checkout/sessions/${encodeURIComponent(sessionId)}`, {
    method: 'GET',
  });
}

function expireCheckoutSession(sessionId) {
  return stripeRequest(
    `/checkout/sessions/${encodeURIComponent(sessionId)}/expire`,
  );
}

function verifyWebhookSignature(payload, signatureHeader) {
  const { webhookSecret } = stripeConfiguration();
  if (!Buffer.isBuffer(payload) || typeof signatureHeader !== 'string') {
    throw new AppError('Invalid Stripe webhook request.', 400);
  }

  const parts = signatureHeader.split(',').reduce((result, part) => {
    const separator = part.indexOf('=');
    if (separator > 0) {
      const key = part.slice(0, separator);
      const value = part.slice(separator + 1);
      result[key] = result[key] || [];
      result[key].push(value);
    }
    return result;
  }, {});
  const timestamp = Number(parts.t?.[0]);
  const signature = parts.v1?.[0];
  if (
    !Number.isInteger(timestamp) ||
    !signature ||
    Math.abs(Date.now() / 1000 - timestamp) > 300
  ) {
    throw new AppError('Stripe webhook signature is missing or expired.', 400);
  }

  const expected = crypto
    .createHmac('sha256', webhookSecret)
    .update(`${timestamp}.`)
    .update(payload)
    .digest();
  const provided = Buffer.from(signature, 'hex');
  if (
    provided.length !== expected.length ||
    !crypto.timingSafeEqual(provided, expected)
  ) {
    throw new AppError('Stripe webhook signature is invalid.', 400);
  }
}

module.exports = {
  isStripeConfigured,
  createCheckoutSession,
  retrieveCheckoutSession,
  expireCheckoutSession,
  verifyWebhookSignature,
};
