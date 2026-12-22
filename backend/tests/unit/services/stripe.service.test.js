const stripeService = require('../../../src/services/payment/stripe.service');

describe('Stripe service', () => {
  const originalFetch = global.fetch;
  const originalEnvironment = {
    key: process.env.STRIPE_SECRET_KEY,
    webhook: process.env.STRIPE_WEBHOOK_SECRET,
    returnUrl: process.env.STRIPE_RETURN_URL,
  };

  beforeEach(() => {
    process.env.STRIPE_SECRET_KEY = 'sk_test_localtestkey';
    process.env.STRIPE_WEBHOOK_SECRET = 'whsec_localtestsecret';
    process.env.STRIPE_RETURN_URL = 'http://localhost:55430';
  });

  afterEach(() => {
    global.fetch = originalFetch;
    if (originalEnvironment.key === undefined) delete process.env.STRIPE_SECRET_KEY;
    else process.env.STRIPE_SECRET_KEY = originalEnvironment.key;
    if (originalEnvironment.webhook === undefined) delete process.env.STRIPE_WEBHOOK_SECRET;
    else process.env.STRIPE_WEBHOOK_SECRET = originalEnvironment.webhook;
    if (originalEnvironment.returnUrl === undefined) delete process.env.STRIPE_RETURN_URL;
    else process.env.STRIPE_RETURN_URL = originalEnvironment.returnUrl;
  });

  test('creates a hosted checkout using server-calculated order prices', async () => {
    let requestBody;
    global.fetch = jest.fn(async (_url, options) => {
      requestBody = new URLSearchParams(options.body);
      return {
        ok: true,
        json: async () => ({
          id: 'cs_test_checkout123',
          url: 'https://checkout.stripe.com/c/pay/cs_test_checkout123',
          client_reference_id: 'order-123',
        }),
      };
    });

    const session = await stripeService.createCheckoutSession({
      id: 'order-123',
      userId: 'user-123',
      orderNumber: 'FLN-20261221-ABC123',
      items: [
        { productName: 'Headphones', unitPrice: 125.5, quantity: 2 },
      ],
    });

    expect(session.id).toBe('cs_test_checkout123');
    expect(requestBody.get('mode')).toBe('payment');
    expect(requestBody.get('line_items[0][price_data][currency]')).toBe('inr');
    expect(requestBody.get('line_items[0][price_data][unit_amount]')).toBe('12550');
    expect(requestBody.get('line_items[0][quantity]')).toBe('2');
    expect(requestBody.get('metadata[order_id]')).toBe('order-123');
    expect(requestBody.get('success_url')).toContain(
      'http://localhost:55430/#/payment-result',
    );
  });

  test('checks Stripe webhook signatures against the raw payload', () => {
    const crypto = require('crypto');
    const payload = Buffer.from('{"type":"checkout.session.completed"}');
    const timestamp = Math.floor(Date.now() / 1000);
    const signature = crypto
      .createHmac('sha256', process.env.STRIPE_WEBHOOK_SECRET)
      .update(`${timestamp}.`)
      .update(payload)
      .digest('hex');

    expect(() =>
      stripeService.verifyWebhookSignature(
        payload,
        `t=${timestamp},v1=${signature}`,
      ),
    ).not.toThrow();
    expect(() =>
      stripeService.verifyWebhookSignature(payload, `t=${timestamp},v1=00`),
    ).toThrow('Stripe webhook signature is invalid.');
  });

  test('requires test or live keys and webhook return configuration', () => {
    process.env.STRIPE_SECRET_KEY = 'placeholder';
    expect(stripeService.isStripeConfigured()).toBe(false);
  });
});
