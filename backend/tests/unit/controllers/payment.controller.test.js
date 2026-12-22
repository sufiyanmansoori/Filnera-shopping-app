jest.mock('../../../src/services/order/order.service', () => ({
  createPendingStripeOrder: jest.fn(),
  getOrderById: jest.fn(),
}));
jest.mock('../../../src/services/supabase/order-store.service', () => ({
  updateOrder: jest.fn(),
}));
jest.mock('../../../src/services/payment/stripe.service', () => ({
  isStripeConfigured: jest.fn(),
  createCheckoutSession: jest.fn(),
}));

const AppError = require('../../../src/exceptions/AppError');
const orderService = require('../../../src/services/order/order.service');
const orderStore = require('../../../src/services/supabase/order-store.service');
const stripeService = require('../../../src/services/payment/stripe.service');
const paymentController = require('../../../src/controllers/order/payment.controller');

describe('payment controller', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  test('returns the saved order ID when Stripe session creation fails', async () => {
    const order = {
      id: 'order-123',
      orderNumber: 'FN-123',
      total: 250,
      paymentStatus: 'pending',
    };
    stripeService.isStripeConfigured.mockReturnValue(true);
    orderService.createPendingStripeOrder.mockResolvedValue({ order });
    stripeService.createCheckoutSession.mockRejectedValue(
      new AppError('Could not connect to Stripe. Please try again.', 502)
    );
    orderStore.updateOrder.mockResolvedValue(order);

    const res = {
      statusCode: 200,
      status(code) {
        this.statusCode = code;
        return this;
      },
      json(body) {
        this.body = body;
        return this;
      },
    };
    const next = jest.fn();

    await paymentController.createCheckout(
      { body: { items: [] }, user: { sub: 'user-123' } },
      res,
      next
    );

    expect(next).not.toHaveBeenCalled();
    expect(res.statusCode).toBe(502);
    expect(res.body).toMatchObject({
      success: false,
      message: 'Could not connect to Stripe. Please try again.',
      errors: { orderId: 'order-123', retryable: true },
    });
    expect(orderStore.updateOrder).toHaveBeenCalledWith(
      'order-123',
      { payment_status: 'failed' },
      {
        expectedStatus: 'pending_payment',
        expectedPaymentStatus: 'pending',
      }
    );
  });
});
