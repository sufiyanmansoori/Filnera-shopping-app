const { asyncHandler } = require('../../utils/helpers');
const AppError = require('../../exceptions/AppError');
const orderService = require('../../services/order/order.service');
const stripeService = require('../../services/payment/stripe.service');

module.exports = {
  handleWebhook: asyncHandler(async (req, res) => {
    stripeService.verifyWebhookSignature(
      req.body,
      req.get('stripe-signature'),
    );

    let event;
    try {
      event = JSON.parse(req.body.toString('utf8'));
    } catch {
      throw new AppError('Stripe webhook payload is invalid.', 400);
    }

    if (
      ['checkout.session.completed', 'checkout.session.async_payment_succeeded']
        .includes(event.type)
    ) {
      const session = event.data?.object;
      if (session?.payment_status === 'paid') {
        const order = await orderService.confirmStripePayment(
          session.metadata?.order_id,
          session,
          session.metadata?.user_id,
        );
        if (!order) throw new AppError('Stripe session references an unknown order.', 404);
      }
    }

    return res.status(200).json({ received: true });
  }),
};
