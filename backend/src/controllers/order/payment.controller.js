const { successResponse, errorResponse } = require('../../utils/response');
const { asyncHandler } = require('../../utils/helpers');
const AppError = require('../../exceptions/AppError');
const orderService = require('../../services/order/order.service');
const orderStore = require('../../services/supabase/order-store.service');
const stripeService = require('../../services/payment/stripe.service');

module.exports = {
  getConfig: asyncHandler(async (_req, res) =>
    successResponse(
      res,
      200,
      { stripeEnabled: stripeService.isStripeConfigured() },
      'Payment configuration fetched'
    )
  ),

  createCheckout: asyncHandler(async (req, res) => {
    if (!stripeService.isStripeConfigured()) {
      throw new AppError(
        'Stripe is not configured. Set its secret key, webhook secret and return URL in backend/.env.',
        503
      );
    }

    let order;
    let previousSession;
    if (typeof req.body?.orderId === 'string') {
      order = await orderService.getOrderById(req.user.sub, req.body.orderId);
      if (!order) throw new AppError('Order not found.', 404);
      if (
        order.paymentMethod !== 'stripe' ||
        order.status !== 'pending_payment' ||
        !['pending', 'failed'].includes(order.paymentStatus)
      ) {
        throw new AppError('This order is not awaiting online payment.', 409);
      }
      if (order.paymentReference) {
        previousSession = await stripeService.retrieveCheckoutSession(order.paymentReference);
        if (previousSession.status === 'open' && previousSession.url) {
          return successResponse(
            res,
            200,
            {
              checkoutUrl: previousSession.url,
              sessionId: previousSession.id,
              order: {
                id: order.id,
                orderNumber: order.orderNumber,
                total: order.total,
              },
            },
            'Existing Stripe checkout resumed'
          );
        }
        if (previousSession.status !== 'expired') {
          throw new AppError(
            'This payment session is still processing. Refresh your order status before retrying.',
            409
          );
        }
      }
    } else {
      const result = await orderService.createPendingStripeOrder(req.user.sub, req.body);
      order = result.order;
    }

    let session;
    try {
      session = await stripeService.createCheckoutSession(order);
    } catch (error) {
      await orderStore.updateOrder(
        order.id,
        { payment_status: 'failed' },
        {
          expectedStatus: 'pending_payment',
          expectedPaymentStatus: order.paymentStatus,
        }
      );
      return errorResponse(
        res,
        Number.isInteger(error.statusCode) ? error.statusCode : 502,
        error.message || 'Could not start Stripe checkout.',
        { orderId: order.id, retryable: true }
      );
    }
    const savedOrder = await orderStore.updateOrder(
      order.id,
      { payment_reference: session.id, payment_status: 'pending' },
      {
        expectedStatus: 'pending_payment',
        expectedPaymentStatus: order.paymentStatus,
      }
    );
    if (!savedOrder) {
      await stripeService.expireCheckoutSession(session.id);
      await orderStore.updateOrder(
        order.id,
        { payment_status: 'failed' },
        {
          expectedStatus: 'pending_payment',
          expectedPaymentStatus: order.paymentStatus,
        }
      );
      throw new AppError(
        'The payment session could not be linked to the order. The session was cancelled.',
        502
      );
    }

    return successResponse(
      res,
      201,
      {
        checkoutUrl: session.url,
        sessionId: session.id,
        order: {
          id: order.id,
          orderNumber: order.orderNumber,
          total: order.total,
        },
      },
      'Stripe checkout created'
    );
  }),

  verifyCheckout: asyncHandler(async (req, res) => {
    const { orderId, sessionId } = req.body || {};
    if (typeof orderId !== 'string' || typeof sessionId !== 'string') {
      throw new AppError('Order and Stripe session IDs are required.', 400);
    }

    const ownedOrder = await orderService.getOrderById(req.user.sub, orderId);
    if (!ownedOrder) throw new AppError('Order not found.', 404);
    if (ownedOrder.paymentMethod !== 'stripe') {
      throw new AppError('This order does not use Stripe checkout.', 400);
    }

    const session = await stripeService.retrieveCheckoutSession(sessionId);
    const order = await orderService.confirmStripePayment(orderId, session, ownedOrder.userId);
    if (!order) throw new AppError('Order not found.', 404);
    return successResponse(res, 200, { order }, 'Payment verified');
  }),
};
