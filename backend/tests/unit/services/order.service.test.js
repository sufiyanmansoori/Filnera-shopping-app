jest.mock('../../../src/models/Product.model', () => ({
  findOne: jest.fn(),
}));
jest.mock('../../../src/models/User.model', () => ({
  findById: jest.fn(),
  findOne: jest.fn(),
}));
jest.mock('../../../src/models/Seller.model', () => ({
  find: jest.fn(),
}));
jest.mock('../../../src/models/Cart.model', () => ({
  updateOne: jest.fn(),
}));
jest.mock('../../../src/services/supabase/order-store.service', () => ({
  createOrderWithItems: jest.fn(),
  getOrders: jest.fn(),
  getOrderById: jest.fn(),
  updateOrder: jest.fn(),
  getSellerOrders: jest.fn(),
  UUID_PATTERN: /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i,
}));
jest.mock('../../../src/services/notification/email.service', () => ({
  sendEmail: jest.fn().mockResolvedValue({
    status: 'skipped',
    message: 'SMTP is not configured.',
  }),
}));
jest.mock('../../../src/services/notification/sms.service', () => ({
  sendSms: jest.fn().mockResolvedValue({
    status: 'skipped',
    message: 'Twilio is not configured.',
  }),
}));
jest.mock('../../../src/services/cart/coupon.service', () => ({
  findValidCoupon: jest.fn(),
}));

const Product = require('../../../src/models/Product.model');
const User = require('../../../src/models/User.model');
const Seller = require('../../../src/models/Seller.model');
const Cart = require('../../../src/models/Cart.model');
const orderStore = require('../../../src/services/supabase/order-store.service');
const emailService = require('../../../src/services/notification/email.service');
const smsService = require('../../../src/services/notification/sms.service');
const couponService = require('../../../src/services/cart/coupon.service');
const orderService = require('../../../src/services/order/order.service');

const address = {
  name: 'Customer',
  phone: '+15555550123',
  house: '12 Main Street',
  city: 'Springfield',
  state: 'CA',
  pincode: '90210',
};
const userId = 'c0a80123-4567-489a-9abc-123456789abc';
const orderId = 'd0a80123-4567-489a-9abc-123456789abc';

function storedOrder(overrides = {}) {
  return {
    id: orderId,
    user_id: userId,
    order_number: 'FLN-20261220-ABC123',
    status: 'confirmed',
    created_at: '2026-12-20T10:00:00.000Z',
    total: 1450,
    subtotal: 1450,
    delivery_fee: 0,
    discount: 0,
    payment_method: 'cod',
    payment_status: 'pending',
    shipping_address: address,
    contact_email: 'customer@example.test',
    sms_updates_enabled: true,
    estimated_delivery: '2026-12-25T10:00:00.000Z',
    tracking_code: 'TRK-ABC123',
    status_history: [],
    notifications: [],
    order_items: [
      {
        product_id: '507f1f77bcf86cd799439011',
        product_name: 'Wireless Headphones',
        product_image: 'https://example.test/headphones.png',
        unit_price: 725,
        quantity: 2,
        variant: 'Default',
        seller: 'Filnera Store',
        seller_id: '',
      },
    ],
    ...overrides,
  };
}

describe('order service', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    User.findById.mockResolvedValue({
      _id: 'customer-1',
      supabaseId: userId,
      email: 'customer@example.test',
    });
    Seller.find.mockResolvedValue([]);
    Product.findOne.mockResolvedValue(null);
    Cart.updateOne.mockResolvedValue({ modifiedCount: 1 });
    orderStore.createOrderWithItems.mockImplementation(async (data, items) =>
      storedOrder({
        order_number: data.order_number,
        total: data.total,
        subtotal: data.subtotal,
        delivery_fee: data.delivery_fee,
        discount: data.discount,
        payment_method: data.payment_method,
        payment_status: data.payment_status,
        shipping_address: data.shipping_address,
        contact_email: data.contact_email,
        sms_updates_enabled: data.sms_updates_enabled,
        estimated_delivery: data.estimated_delivery,
        tracking_code: data.tracking_code,
        status: data.status,
        status_history: data.status_history,
        order_items: items,
      })
    );
    orderStore.getOrderById.mockResolvedValue(storedOrder());
    orderStore.updateOrder.mockResolvedValue(storedOrder());
    emailService.sendEmail.mockResolvedValue({
      status: 'skipped',
      message: 'SMTP is not configured.',
    });
    smsService.sendSms.mockResolvedValue({
      status: 'skipped',
      message: 'Twilio is not configured.',
    });
    couponService.findValidCoupon.mockReset();
  });

  test('creates an order using database product prices and records notifications', async () => {
    Product.findOne.mockResolvedValue({
      _id: '507f1f77bcf86cd799439011',
      name: 'Wireless Headphones',
      imageUrl: 'https://example.test/headphones.png',
      price: 725,
      stock: 5,
      sellerName: 'Filnera Store',
    });
    const result = await orderService.createOrder('customer-1', {
      items: [
        {
          productId: '507f1f77bcf86cd799439011',
          quantity: 2,
          price: 1,
        },
      ],
      shippingAddress: address,
      paymentMethod: 'cod',
      smsOptIn: true,
    });

    expect(result.order).toMatchObject({
      id: orderId,
      status: 'confirmed',
      orderNumber: expect.stringMatching(/^FLN-/),
      subtotal: 1450,
      total: 1450,
      items: [{ productName: 'Wireless Headphones', unitPrice: 725, quantity: 2 }],
    });
    expect(Date.parse(result.order.estimatedDelivery)).not.toBeNaN();
    expect(result.notifications.map((item) => item.status)).toEqual(['skipped', 'skipped']);
    expect(emailService.sendEmail).toHaveBeenCalledWith(
      expect.objectContaining({ to: 'customer@example.test' })
    );
    expect(smsService.sendSms).toHaveBeenCalledWith(expect.objectContaining({ to: address.phone }));
    expect(Cart.updateOne).toHaveBeenCalledWith({ userId: 'customer-1' }, { $set: { items: [] } });
    expect(orderStore.createOrderWithItems).toHaveBeenCalledWith(
      expect.objectContaining({
        user_id: userId,
        order_number: expect.stringMatching(/^FLN-/),
      }),
      [
        expect.objectContaining({
          product_id: '507f1f77bcf86cd799439011',
          unit_price: 725,
          quantity: 2,
        }),
      ]
    );
  });

  test('prices selected variants and revalidates coupon discount from server totals', async () => {
    Product.findOne.mockResolvedValue({
      _id: '507f1f77bcf86cd799439011',
      name: 'Wireless Headphones',
      imageUrl: 'https://example.test/headphones.png',
      price: 725,
      stock: 5,
      sellerName: 'Filnera Store',
      variants: [
        {
          _id: '507f1f77bcf86cd799439012',
          sku: 'HEAD-BLACK',
          color: 'Black',
          price: 800,
          stock: 3,
          imageUrl: 'https://example.test/headphones-black.png',
        },
      ],
    });
    couponService.findValidCoupon.mockResolvedValue({ discount: 160 });

    await orderService.createOrder('customer-1', {
      items: [
        {
          productId: '507f1f77bcf86cd799439011',
          variantId: '507f1f77bcf86cd799439012',
          quantity: 2,
          price: 1,
        },
      ],
      shippingAddress: address,
      couponCode: 'filnera20',
      discount: 9999,
    });

    expect(couponService.findValidCoupon).toHaveBeenCalledWith('filnera20', 1600);
    expect(orderStore.createOrderWithItems).toHaveBeenCalledWith(
      expect.objectContaining({ subtotal: 1600, discount: 160, total: 1440 }),
      [
        expect.objectContaining({
          unit_price: 800,
          quantity: 2,
          variant: 'Black',
          product_image: 'https://example.test/headphones-black.png',
        }),
      ]
    );
  });

  test('retries failed email and opted-in SMS notifications for the order owner', async () => {
    const previousNotifications = [
      {
        channel: 'email',
        destination: 'customer@example.test',
        status: 'failed',
        message: 'Email delivery failed.',
      },
      {
        channel: 'sms',
        destination: address.phone,
        status: 'skipped',
        message: 'Twilio is not configured.',
      },
    ];
    orderStore.getOrderById.mockResolvedValue(
      storedOrder({ notifications: previousNotifications })
    );
    orderStore.updateOrder.mockImplementation(async (_id, update) =>
      storedOrder({
        notifications: update.notifications,
      })
    );
    emailService.sendEmail.mockResolvedValue({ status: 'sent' });
    smsService.sendSms.mockResolvedValue({ status: 'sent' });

    const order = await orderService.retryOrderNotifications('customer-1', orderId);

    expect(orderStore.getOrderById).toHaveBeenCalledWith(orderId, {
      userId,
      admin: false,
    });
    expect(emailService.sendEmail).toHaveBeenCalledWith(
      expect.objectContaining({ to: 'customer@example.test' })
    );
    expect(smsService.sendSms).toHaveBeenCalledWith(expect.objectContaining({ to: address.phone }));
    expect(order.notifications.slice(-2).map((item) => item.status)).toEqual(['sent', 'sent']);
  });

  test('explains when Twilio has no permission to send to the destination country', async () => {
    orderStore.getOrderById.mockResolvedValue(
      storedOrder({
        notifications: [
          {
            channel: 'email',
            destination: 'customer@example.test',
            status: 'sent',
          },
          {
            channel: 'sms',
            destination: address.phone,
            status: 'failed',
            message: 'SMS delivery failed.',
          },
        ],
      })
    );
    orderStore.updateOrder.mockImplementation(async (_id, update) =>
      storedOrder({ notifications: update.notifications })
    );
    smsService.sendSms.mockRejectedValue(
      Object.assign(new Error('Twilio rejected this destination.'), {
        code: 21408,
        statusCode: 400,
      })
    );

    const result = await orderService.retryOrderNotifications(userId, orderId);

    expect(result.notifications.at(-1)).toMatchObject({
      channel: 'sms',
      status: 'failed',
      message: expect.stringContaining('Enable the country in Twilio Geo Permissions.'),
    });
  });

  test('does not retry SMS that the customer did not opt in to receive', async () => {
    orderStore.getOrderById.mockResolvedValue(
      storedOrder({
        sms_updates_enabled: false,
        notifications: [
          {
            channel: 'sms',
            destination: address.phone,
            status: 'skipped',
            message: 'Customer did not opt in to SMS updates.',
          },
        ],
      })
    );

    await expect(orderService.retryOrderNotifications('customer-1', orderId)).rejects.toMatchObject(
      { statusCode: 409 }
    );
    expect(smsService.sendSms).not.toHaveBeenCalled();
  });

  test('rejects client-selected prices and quantities above inventory', async () => {
    Product.findOne.mockResolvedValue({
      id: 'p-1',
      name: 'AeroFlex Smartwatch',
      price: 249,
      stock: 1,
    });

    await expect(
      orderService.createOrder('customer-1', {
        items: [{ productId: 'p-1', quantity: 2, price: 0.01 }],
        shippingAddress: address,
      })
    ).rejects.toMatchObject({ statusCode: 409 });
    expect(orderStore.createOrderWithItems).not.toHaveBeenCalled();
  });

  test('requires a linked Supabase Auth user before order creation', async () => {
    User.findById.mockResolvedValue({
      _id: 'customer-legacy',
      email: 'legacy@example.test',
    });

    await expect(
      orderService.createOrder('customer-legacy', {
        items: [{ productId: 'p-1', quantity: 1 }],
        shippingAddress: address,
      })
    ).rejects.toMatchObject({ statusCode: 403 });
    expect(Product.findOne).not.toHaveBeenCalled();
    expect(orderStore.createOrderWithItems).not.toHaveBeenCalled();
  });

  test('emails each seller once with only their items and fulfillment address', async () => {
    const seller = {
      _id: 'seller-1',
      shopName: 'Northstar Shop',
      displayName: 'Shop Owner',
      email: 'seller@example.test',
    };
    Seller.find.mockResolvedValue([seller]);
    Product.findOne.mockResolvedValue({
      _id: '507f1f77bcf86cd799439011',
      name: 'Wireless Headphones',
      imageUrl: 'https://example.test/headphones.png',
      price: 725,
      stock: 5,
      sellerName: 'Northstar Shop',
      sellerId: 'seller-1',
    });
    orderStore.createOrderWithItems.mockResolvedValue(
      storedOrder({
        total: 725,
        subtotal: 725,
        order_items: [
          {
            product_id: '507f1f77bcf86cd799439011',
            product_name: 'Wireless Headphones',
            product_image: 'https://example.test/headphones.png',
            unit_price: 725,
            quantity: 1,
            variant: 'Default',
            seller: 'Northstar Shop',
            seller_id: 'seller-1',
          },
        ],
      })
    );

    const result = await orderService.createOrder('customer-1', {
      items: [{ productId: '507f1f77bcf86cd799439011', quantity: 1 }],
      shippingAddress: address,
    });

    expect(Seller.find).toHaveBeenCalledWith({ _id: { $in: ['seller-1'] } });
    expect(emailService.sendEmail).toHaveBeenCalledWith(
      expect.objectContaining({
        to: 'seller@example.test',
        subject: expect.stringContaining('New Filnera order'),
        text: expect.stringContaining('12 Main Street'),
      })
    );
    expect(result.order.notifications).toContainEqual(
      expect.objectContaining({
        channel: 'seller_email',
        destination: 'Northstar Shop',
        status: 'skipped',
      })
    );
  });

  test('rejects non-COD orders that bypass the secure checkout route', async () => {
    await expect(
      orderService.createOrder('customer-1', {
        items: [{ productId: 'p-1', quantity: 1 }],
        shippingAddress: address,
        paymentMethod: 'card',
      })
    ).rejects.toMatchObject({ statusCode: 400 });
    expect(Product.findOne).not.toHaveBeenCalled();
    expect(orderStore.createOrderWithItems).not.toHaveBeenCalled();
  });

  test('creates Stripe orders as pending and defers fulfillment notifications', async () => {
    Product.findOne.mockResolvedValue({
      _id: '507f1f77bcf86cd799439011',
      name: 'Wireless Headphones',
      price: 725,
      stock: 5,
    });

    const result = await orderService.createPendingStripeOrder('customer-1', {
      items: [{ productId: '507f1f77bcf86cd799439011', quantity: 1 }],
      shippingAddress: address,
      smsOptIn: true,
    });

    expect(result.order).toMatchObject({
      status: 'pending_payment',
      paymentMethod: 'stripe',
      paymentStatus: 'pending',
      total: 725,
    });
    expect(orderStore.createOrderWithItems).toHaveBeenCalledWith(
      expect.objectContaining({
        status: 'pending_payment',
        payment_method: 'stripe',
        payment_status: 'pending',
      }),
      expect.any(Array)
    );
    expect(Cart.updateOne).not.toHaveBeenCalled();
    expect(emailService.sendEmail).not.toHaveBeenCalled();
    expect(smsService.sendSms).not.toHaveBeenCalled();
  });

  test('confirms Stripe payment only when the paid session matches the order', async () => {
    const session = {
      id: 'cs_test_checkout123',
      mode: 'payment',
      payment_status: 'paid',
      client_reference_id: orderId,
      currency: 'inr',
      amount_total: 145000,
      metadata: { order_id: orderId, user_id: userId },
    };
    orderStore.getOrderById.mockResolvedValue(
      storedOrder({
        status: 'pending_payment',
        payment_method: 'stripe',
        payment_status: 'pending',
        payment_reference: session.id,
      })
    );
    orderStore.updateOrder.mockResolvedValue(
      storedOrder({
        status: 'confirmed',
        payment_method: 'stripe',
        payment_status: 'paid',
        payment_reference: session.id,
      })
    );
    User.findOne.mockResolvedValue({ _id: 'customer-1' });

    const order = await orderService.confirmStripePayment(orderId, session, userId);

    expect(order).toMatchObject({
      status: 'confirmed',
      paymentMethod: 'stripe',
      paymentStatus: 'paid',
    });
    expect(orderStore.updateOrder).toHaveBeenCalledWith(
      orderId,
      expect.objectContaining({
        status: 'confirmed',
        payment_status: 'paid',
        payment_reference: session.id,
      }),
      { expectedStatus: 'pending_payment', expectedPaymentStatus: 'pending' }
    );
    expect(Cart.updateOne).toHaveBeenCalledWith({ userId: 'customer-1' }, { $set: { items: [] } });
  });

  test('rejects Stripe sessions with a mismatched amount', async () => {
    const session = {
      id: 'cs_test_checkout123',
      mode: 'payment',
      payment_status: 'paid',
      client_reference_id: orderId,
      currency: 'inr',
      amount_total: 1,
      metadata: { order_id: orderId, user_id: userId },
    };
    orderStore.getOrderById.mockResolvedValue(
      storedOrder({
        status: 'pending_payment',
        payment_method: 'stripe',
        payment_status: 'pending',
        payment_reference: session.id,
      })
    );

    await expect(orderService.confirmStripePayment(orderId, session, userId)).rejects.toMatchObject(
      { statusCode: 400 }
    );
    expect(orderStore.updateOrder).not.toHaveBeenCalled();
  });

  test('advances delivery status, timestamps it, and sends an update', async () => {
    orderStore.getOrderById.mockResolvedValue(
      storedOrder({
        status: 'shipped',
        status_history: [],
      })
    );
    orderStore.updateOrder.mockResolvedValue(
      storedOrder({
        status: 'out_for_delivery',
        status_history: [
          {
            status: 'out_for_delivery',
            message: 'Your order is out for delivery today.',
            at: '2026-12-20T10:00:00.000Z',
          },
        ],
      })
    );

    const updated = await orderService.updateOrderStatus(orderId, 'out_for_delivery');

    expect(updated.status).toBe('out_for_delivery');
    expect(updated.statusHistory[0]).toMatchObject({
      status: 'out_for_delivery',
      message: 'Your order is out for delivery today.',
    });
    expect(smsService.sendSms).toHaveBeenCalledWith(expect.objectContaining({ to: address.phone }));
    expect(orderStore.updateOrder).toHaveBeenCalledWith(
      orderId,
      expect.objectContaining({
        status: 'out_for_delivery',
        status_history: [
          expect.objectContaining({
            status: 'out_for_delivery',
          }),
        ],
      }),
      { expectedStatus: 'shipped' }
    );
  });

  test('rejects moving an order backwards in its delivery journey', async () => {
    orderStore.getOrderById.mockResolvedValue(
      storedOrder({
        status: 'shipped',
        status_history: [],
      })
    );

    await expect(orderService.updateOrderStatus(orderId, 'packed')).rejects.toMatchObject({
      statusCode: 409,
    });
    expect(orderStore.updateOrder).not.toHaveBeenCalled();
  });

  test('stores custom courier tracking message and location in the status timeline', async () => {
    orderStore.getOrderById.mockResolvedValue(
      storedOrder({ status: 'shipped', status_history: [] })
    );
    orderStore.updateOrder.mockImplementation(async (_id, update) =>
      storedOrder({
        status: update.status,
        status_history: update.status_history,
      })
    );

    await orderService.updateOrderStatus(orderId, 'out_for_delivery', {
      message: 'Courier is nearby.',
      location: 'Lucknow Hub',
    });

    expect(orderStore.updateOrder).toHaveBeenCalledWith(
      orderId,
      expect.objectContaining({
        status_history: [
          expect.objectContaining({
            status: 'out_for_delivery',
            message: 'Courier is nearby.',
            location: 'Lucknow Hub',
          }),
        ],
      }),
      { expectedStatus: 'shipped' }
    );
  });
});
