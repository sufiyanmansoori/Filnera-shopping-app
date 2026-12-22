const crypto = require('crypto');
const mongoose = require('mongoose');
const Product = require('../../models/Product.model');
const User = require('../../models/User.model');
const Seller = require('../../models/Seller.model');
const Cart = require('../../models/Cart.model');
const orderStore = require('../supabase/order-store.service');
const { cartAndOrderProducts: fallbackProducts } = require('../../data/marketplaceCatalog');
const emailService = require('../notification/email.service');
const smsService = require('../notification/sms.service');
const couponService = require('../cart/coupon.service');
const AppError = require('../../exceptions/AppError');

const ORDER_STATUSES = [
  'pending_payment',
  'confirmed',
  'processing',
  'packed',
  'shipped',
  'out_for_delivery',
  'delivered',
  'cancelled',
];
const STATUS_MESSAGES = {
  pending_payment: 'Complete payment to confirm your order.',
  confirmed: 'Your order has been confirmed.',
  processing: 'The seller is preparing your order.',
  packed: 'Your order has been packed.',
  shipped: 'Your order has left the seller and is on its way.',
  out_for_delivery: 'Your order is out for delivery today.',
  delivered: 'Your order has been delivered.',
  cancelled: 'Your order has been cancelled.',
};

function normalizeOrder(order) {
  const value = order;
  const items = value.order_items || value.items || [];
  return {
    ...value,
    _id: String(value.id),
    id: String(value.id),
    orderId: String(value.id),
    userId: String(value.user_id),
    createdAt: value.created_at,
    updatedAt: value.updated_at,
    subtotal: Number(value.subtotal),
    deliveryFee: Number(value.delivery_fee || 0),
    discount: Number(value.discount || 0),
    total: Number(value.total),
    paymentMethod: value.payment_method,
    paymentStatus: value.payment_status,
    paymentReference: value.payment_reference || '',
    shippingAddress: value.shipping_address,
    contactEmail: value.contact_email || '',
    smsUpdatesEnabled: value.sms_updates_enabled === true,
    orderNumber: value.order_number,
    estimatedDelivery: value.estimated_delivery ? new Date(value.estimated_delivery) : null,
    trackingCode: value.tracking_code,
    statusHistory: value.status_history || [],
    notifications: value.notifications || [],
    items: items.map((item) => ({
      ...item,
      productId: item.product_id,
      productName: item.product_name,
      productImage: item.product_image,
      unitPrice: Number(item.unit_price),
      variant: item.variant,
      sellerId: item.seller_id,
    })),
  };
}

async function findProduct(productId) {
  if (typeof productId !== 'string' || !productId.trim()) return null;
  if (mongoose.isObjectIdOrHexString(productId)) {
    const product = await Product.findOne({
      _id: productId,
      isActive: { $ne: false },
    });
    if (product) return product;
  }
  const bySku = await Product.findOne({
    sku: productId,
    isActive: { $ne: false },
  });
  if (bySku) return bySku;
  return fallbackProducts.find((product) => product.id === productId) || null;
}

async function prepareItems(items) {
  if (!Array.isArray(items) || items.length === 0 || items.length > 100) {
    throw new AppError('An order must contain between 1 and 100 items.', 400);
  }

  const prepared = await Promise.all(
    items.map(async (item) => {
      const quantity = Number(item.quantity);
      if (!Number.isInteger(quantity) || quantity < 1 || quantity > 99) {
        throw new AppError('Each item quantity must be between 1 and 99.', 400);
      }

      const product = await findProduct(String(item.productId || item.id || ''));
      if (!product) throw new AppError('One of the selected products is unavailable.', 404);
      const stock = Number(product.stock) || 0;
      let selectedVariant = null;
      if (Array.isArray(product.variants) && product.variants.length > 0) {
        const variantInput = item.variantId || item.variantSku || item.variant;
        const variantKey = String(
          typeof variantInput === 'object'
            ? variantInput.id || variantInput._id || variantInput.sku || ''
            : variantInput || ''
        ).trim();
        const matchingVariants = product.variants.filter((variant) => {
          const label = [variant.size, variant.color].filter(Boolean).join(' / ');
          const values = [variant._id, variant.sku, label];
          if (!variant.color) values.push(variant.size);
          if (!variant.size) values.push(variant.color);
          return values.some(
            (value) => value && String(value).trim().toLowerCase() === variantKey.toLowerCase()
          );
        });
        if (matchingVariants.length !== 1) {
          throw new AppError(`Choose an available variant for ${product.name}.`, 400);
        }
        [selectedVariant] = matchingVariants;
        if (quantity > Number(selectedVariant.stock || 0)) {
          throw new AppError(`${product.name} does not have enough stock for that variant.`, 409);
        }
      } else if (quantity > stock) {
        throw new AppError(`${product.name} does not have enough stock.`, 409);
      }
      const unitPrice = Math.round(Number(selectedVariant?.price ?? product.price) * 100) / 100;
      if (!Number.isFinite(unitPrice) || unitPrice < 0) {
        throw new AppError(`${product.name} has an invalid price.`, 409);
      }

      const id = String(product._id || product.id || product.sku);
      const variantName = selectedVariant
        ? [selectedVariant.size, selectedVariant.color].filter(Boolean).join(' / ') ||
          selectedVariant.sku ||
          String(selectedVariant._id)
        : String(item.variant || 'Default').slice(0, 100);
      return {
        productId: id,
        productName: product.name,
        productImage: selectedVariant?.imageUrl || product.imageUrl || product.image_url || '',
        unitPrice,
        quantity,
        variant: variantName.slice(0, 100),
        seller: product.sellerName || 'Filnera Store',
        sellerId: String(product.sellerId || ''),
      };
    })
  );
  return prepared;
}

function validateAddress(address) {
  const fields = ['name', 'phone', 'house', 'city', 'state', 'pincode'];
  if (!address || typeof address !== 'object') {
    throw new AppError('A delivery address is required.', 400);
  }
  const sanitized = Object.fromEntries(
    fields.map((field) => [
      field,
      String(address[field] || '')
        .trim()
        .slice(0, 160),
    ])
  );
  if (fields.some((field) => !sanitized[field])) {
    throw new AppError('Complete all delivery address and phone fields.', 400);
  }
  if (sanitized.phone.length < 7 || sanitized.phone.length > 24) {
    throw new AppError('Enter a valid delivery phone number.', 400);
  }
  return sanitized;
}

function notificationRecord(channel, destination, delivery) {
  return {
    channel,
    destination: destination || '',
    status: delivery.status,
    message: delivery.message || '',
    sentAt: delivery.status === 'sent' ? new Date() : undefined,
  };
}

function notificationFailureMessage(channel, error) {
  const providerCode = Number(error?.code || error?.responseCode || error?.statusCode);
  if (channel === 'email' && (error?.code === 'EAUTH' || providerCode === 535)) {
    return 'Gmail rejected SMTP login. Set SMTP_USER and a Google App Password in backend/.env, then restart the backend.';
  }
  if (channel === 'email') {
    return 'Email delivery failed. Check SMTP_HOST, SMTP_PORT, SMTP_USER, SMTP_PASS, and SMTP_FROM in backend/.env.';
  }
  if (providerCode === 20003) {
    return 'Twilio rejected its credentials. Check TWILIO_ACCOUNT_SID and TWILIO_AUTH_TOKEN.';
  }
  if (providerCode === 401 || providerCode === 403) {
    return 'Twilio rejected the account credentials or sender number. Check the Twilio account and configured phone number.';
  }
  if (providerCode === 21608) {
    return 'Twilio trial accounts can only send to verified recipient numbers.';
  }
  if (providerCode === 21408) {
    return 'Twilio is not enabled to send SMS to this destination country. Enable the country in Twilio Geo Permissions.';
  }
  if (providerCode === 21606) {
    return 'Twilio rejected the sender number. Use an SMS-capable Twilio number or a configured Messaging Service.';
  }
  if (providerCode === 21610) {
    return 'The recipient opted out of SMS. Remove this number from the opt-out list before retrying.';
  }
  if (providerCode === 30007) {
    return 'The recipient carrier filtered this SMS. Check Twilio message logs and use an approved sender.';
  }
  if (providerCode === 21211 || providerCode === 21614) {
    return 'Twilio rejected the phone number. Use a valid international number such as +919628190680.';
  }
  if (
    ['ECONNREFUSED', 'ECONNRESET', 'ENOTFOUND', 'ETIMEDOUT', 'TimeoutError'].includes(
      String(error?.code || error?.name)
    )
  ) {
    return 'The backend could not connect to Twilio. Check server internet access and retry.';
  }
  if (providerCode >= 500) {
    return 'Twilio is temporarily unavailable. Retry the SMS notification later.';
  }
  return 'SMS delivery failed. Check the Twilio account, sender number, and backend logs.';
}

function logNotificationFailure(order, channel, error) {
  console.error(
    `Order ${order.orderNumber} ${channel} notification failed:`,
    error?.code || error?.responseCode || error?.statusCode || 'unknown provider error'
  );
  return notificationRecord(
    channel,
    channel === 'email' ? order.contactEmail : order.shippingAddress.phone,
    {
      status: 'failed',
      message: notificationFailureMessage(channel, error),
    }
  );
}

function isRetryableNotification(notification) {
  if (!notification || notification.status === 'sent') return false;
  const message = String(notification.message || '').toLowerCase();
  return (
    !message.includes('did not opt in') &&
    !message.includes('no destination') &&
    !message.includes('disabled by backend configuration')
  );
}

function notificationEmail(order) {
  const productsList = order.items
    .map((item) => `${item.productName} x ${item.quantity} — ₹${item.unitPrice * item.quantity}`)
    .join('\n');
  const trackingUrl = `${process.env.CLIENT_URL || 'http://localhost:3000'}/order/${order._id}`;
  const text = [
    `Hi ${order.shippingAddress.name},`,
    '',
    `Your Filnera order ${order.orderNumber} is confirmed.`,
    '',
    productsList,
    '',
    `Total: ₹${order.total}`,
    `Estimated delivery: ${order.estimatedDelivery.toDateString()}`,
    `Track your order: ${trackingUrl}`,
  ].join('\n');
  const html = `<h2>Your Filnera order is confirmed</h2><p>Hi ${escapeHtml(order.shippingAddress.name)},</p><p>Order <strong>${escapeHtml(order.orderNumber)}</strong></p><ul>${order.items.map((item) => `<li>${escapeHtml(item.productName)} × ${item.quantity} — ₹${item.unitPrice * item.quantity}</li>`).join('')}</ul><p>Total: ₹${order.total}</p><p>Estimated delivery: ${order.estimatedDelivery.toDateString()}</p><p><a href="${escapeHtml(trackingUrl)}">Track your order</a></p>`;
  return { text, html };
}

function escapeHtml(value) {
  return String(value).replace(
    /[&<>"']/g,
    (character) =>
      ({
        '&': '&amp;',
        '<': '&lt;',
        '>': '&gt;',
        '"': '&quot;',
        "'": '&#39;',
      })[character]
  );
}

function sellerNotificationEmail(order, seller, items) {
  const address = order.shippingAddress;
  const itemLines = items
    .map((item) => `${item.productName} x ${item.quantity} — ₹${item.unitPrice * item.quantity}`)
    .join('\n');
  const destination = [
    address.name,
    address.house,
    address.city,
    address.state,
    address.pincode,
    `Phone: ${address.phone}`,
  ]
    .filter(Boolean)
    .join(', ');
  const text = [
    `Hi ${seller.displayName || seller.shopName},`,
    '',
    `A new order (${order.orderNumber}) includes products from ${seller.shopName}.`,
    itemLines,
    '',
    `Customer delivery details: ${destination}`,
    `Order total: ₹${order.total}`,
    `Estimated delivery: ${order.estimatedDelivery.toDateString()}`,
  ].join('\n');
  const html = `<h2>New Filnera order</h2><p>Hi ${escapeHtml(seller.displayName || seller.shopName)},</p><p>Order <strong>${escapeHtml(order.orderNumber)}</strong> includes items from ${escapeHtml(seller.shopName)}.</p><ul>${items.map((item) => `<li>${escapeHtml(item.productName)} × ${item.quantity} — ₹${item.unitPrice * item.quantity}</li>`).join('')}</ul><p>Customer delivery details: ${escapeHtml(destination)}</p><p>Order total: ₹${order.total}</p><p>Estimated delivery: ${escapeHtml(order.estimatedDelivery.toDateString())}</p>`;
  return { text, html };
}

async function dispatchSellerOrderNotifications(order) {
  const itemsBySeller = new Map();
  for (const item of order.items) {
    if (!item.sellerId) continue;
    const items = itemsBySeller.get(item.sellerId) || [];
    items.push(item);
    itemsBySeller.set(item.sellerId, items);
  }
  if (itemsBySeller.size === 0) return [];

  const sellers = await Seller.find({
    _id: { $in: [...itemsBySeller.keys()] },
  });
  const sellersById = new Map(sellers.map((seller) => [String(seller._id), seller]));
  const deliveries = [...itemsBySeller.entries()].map(async ([sellerId, items]) => {
    const seller = sellersById.get(sellerId);
    if (!seller || !seller.email) {
      return notificationRecord('seller_email', seller?.shopName || sellerId, {
        status: 'skipped',
        message: 'Seller email is not available.',
      });
    }

    const content = sellerNotificationEmail(order, seller, items);
    try {
      const delivery = await emailService.sendEmail({
        to: seller.email,
        subject: `New Filnera order: ${order.orderNumber}`,
        ...content,
      });
      return notificationRecord('seller_email', seller.shopName, delivery);
    } catch (error) {
      console.error(
        `Order ${order.orderNumber} seller email notification failed:`,
        error?.code || error?.responseCode || 'unknown provider error'
      );
      return notificationRecord('seller_email', seller.shopName, {
        status: 'failed',
        message: notificationFailureMessage('email', error),
      });
    }
  });
  return Promise.all(deliveries);
}

async function dispatchOrderNotifications(order) {
  const email = order.contactEmail;
  const phone = order.shippingAddress.phone;
  const emailContent = notificationEmail(order);
  const smsText = `Filnera: order ${order.orderNumber} confirmed. Total ₹${order.total}. Estimated delivery ${order.estimatedDelivery.toDateString()}. Track: ${process.env.CLIENT_URL || 'http://localhost:3000'}/order/${order._id}`;

  const results = await Promise.allSettled([
    emailService.sendEmail({
      to: email,
      subject: `Filnera order confirmed: ${order.orderNumber}`,
      ...emailContent,
    }),
    order.smsUpdatesEnabled
      ? smsService.sendSms({ to: phone, message: smsText })
      : Promise.resolve({
          status: 'skipped',
          message: 'Customer did not opt in to SMS updates.',
        }),
  ]);
  const notifications = results.map((result, index) => {
    const channel = index === 0 ? 'email' : 'sms';
    const destination = index === 0 ? email : phone;
    if (result.status === 'fulfilled') {
      return notificationRecord(channel, destination, result.value);
    }
    return logNotificationFailure(order, channel, result.reason);
  });
  notifications.push(...(await dispatchSellerOrderNotifications(order)));

  order.notifications = notifications;
  const savedOrder = await orderStore.updateOrder(order.id, { notifications });
  if (!savedOrder) {
    throw new AppError('Order notification results could not be saved.', 502);
  }
  return notifications;
}

async function retryOrderNotifications(userId, orderId, admin = false) {
  const order = await getOrderById(userId, orderId, admin);
  if (!order) return null;

  const latestNotification = (channel) =>
    order.notifications.filter((notification) => notification.channel === channel).at(-1);
  const emailNotification = latestNotification('email');
  const smsNotification = latestNotification('sms');
  const retryEmail = isRetryableNotification(emailNotification) && Boolean(order.contactEmail);
  const retrySms =
    order.smsUpdatesEnabled &&
    isRetryableNotification(smsNotification) &&
    Boolean(order.shippingAddress.phone);
  if (!retryEmail && !retrySms) {
    throw new AppError('There are no failed opted-in notifications to retry.', 409);
  }

  const emailContent = notificationEmail(order);
  const smsText = `Filnera: order ${order.orderNumber} confirmed. Total ₹${order.total}. Estimated delivery ${order.estimatedDelivery.toDateString()}. Track: ${process.env.CLIENT_URL || 'http://localhost:3000'}/order/${order.id}`;
  const deliveries = await Promise.all([
    retryEmail
      ? emailService
          .sendEmail({
            to: order.contactEmail,
            subject: `Filnera order confirmed: ${order.orderNumber}`,
            ...emailContent,
          })
          .then(
            (delivery) => notificationRecord('email', order.contactEmail, delivery),
            (error) => logNotificationFailure(order, 'email', error)
          )
      : null,
    retrySms
      ? smsService
          .sendSms({
            to: order.shippingAddress.phone,
            message: smsText,
          })
          .then(
            (delivery) => notificationRecord('sms', order.shippingAddress.phone, delivery),
            (error) => logNotificationFailure(order, 'sms', error)
          )
      : null,
  ]);
  order.notifications.push(...deliveries.filter(Boolean));
  const savedOrder = await orderStore.updateOrder(orderId, { notifications: order.notifications });
  if (!savedOrder) {
    throw new AppError('Notification retry results could not be saved.', 502);
  }
  return normalizeOrder(savedOrder);
}

async function dispatchStatusNotifications(order) {
  const message = `${STATUS_MESSAGES[order.status]} Order ${order.orderNumber}. Estimated delivery: ${order.estimatedDelivery.toDateString()}.`;
  const results = await Promise.allSettled([
    emailService.sendEmail({
      to: order.contactEmail,
      subject: `Filnera order update: ${order.orderNumber}`,
      text: message,
      html: `<p>${escapeHtml(message)}</p>`,
    }),
    order.smsUpdatesEnabled
      ? smsService.sendSms({
          to: order.shippingAddress.phone,
          message: `Filnera update: ${message}`,
        })
      : Promise.resolve({
          status: 'skipped',
          message: 'Customer did not opt in to SMS updates.',
        }),
  ]);
  const records = results.map((result, index) => {
    const channel = index === 0 ? 'email' : 'sms';
    const destination = index === 0 ? order.contactEmail : order.shippingAddress.phone;
    if (result.status === 'fulfilled') {
      return notificationRecord(channel, destination, result.value);
    }
    return logNotificationFailure(order, channel, result.reason);
  });
  order.notifications.push(...records);
  const savedOrder = await orderStore.updateOrder(order.id, { notifications: order.notifications });
  if (!savedOrder) {
    throw new AppError('Order notification results could not be saved.', 502);
  }
  return savedOrder;
}

async function createOrderRecord(userId, input, paymentMethod) {
  if (!input || typeof input !== 'object' || Array.isArray(input)) {
    throw new AppError('Order details are required.', 400);
  }
  const user = await User.findById(userId);
  if (!user) throw new AppError('Your account could not be found.', 404);
  if (!orderStore.UUID_PATTERN.test(user.supabaseId || '')) {
    throw new AppError('Sign in with your verified Supabase account before placing an order.', 403);
  }

  const items = await prepareItems(input.items);
  const shippingAddress = validateAddress(input.shippingAddress);
  const subtotal =
    Math.round(items.reduce((total, item) => total + item.unitPrice * item.quantity, 0) * 100) /
    100;
  const coupon = input.couponCode
    ? await couponService.findValidCoupon(input.couponCode, subtotal)
    : null;
  const discount = coupon?.discount || 0;
  const deliveryFee = 0;
  const total = Math.round((subtotal + deliveryFee - discount) * 100) / 100;
  if (paymentMethod === 'stripe' && total <= 0) {
    throw new AppError('Online payment requires an order total greater than zero.', 400);
  }
  const now = new Date();
  const estimatedDelivery = new Date(now);
  estimatedDelivery.setDate(estimatedDelivery.getDate() + 5);
  const orderNumber = `FLN-${now.toISOString().slice(0, 10).replace(/-/g, '')}-${crypto.randomBytes(3).toString('hex').toUpperCase()}`;
  const trackingCode = `TRK-${crypto.randomBytes(5).toString('hex').toUpperCase()}`;

  const storedOrder = await orderStore.createOrderWithItems(
    {
      user_id: user.supabaseId,
      order_number: orderNumber,
      subtotal,
      delivery_fee: deliveryFee,
      discount,
      total,
      payment_method: paymentMethod,
      payment_status: 'pending',
      shipping_address: shippingAddress,
      contact_email: user.email || '',
      sms_updates_enabled: input.smsOptIn === true,
      estimated_delivery: estimatedDelivery.toISOString(),
      tracking_code: trackingCode,
      status: paymentMethod === 'stripe' ? 'pending_payment' : 'confirmed',
      status_history: [
        {
          status: paymentMethod === 'stripe' ? 'pending_payment' : 'confirmed',
          message: STATUS_MESSAGES[paymentMethod === 'stripe' ? 'pending_payment' : 'confirmed'],
          at: now.toISOString(),
        },
      ],
      notifications: [],
      notes: String(input.notes || '')
        .trim()
        .slice(0, 500),
    },
    items.map((item) => ({
      product_id: item.productId,
      product_name: item.productName,
      product_image: item.productImage,
      unit_price: item.unitPrice,
      quantity: item.quantity,
      variant: item.variant,
      seller: item.seller,
      seller_id: item.sellerId,
    }))
  );
  if (
    !storedOrder ||
    typeof storedOrder.id !== 'string' ||
    !orderStore.UUID_PATTERN.test(storedOrder.id)
  ) {
    throw new AppError('Order storage returned an invalid order ID.', 502);
  }
  const order = normalizeOrder(storedOrder);

  if (paymentMethod === 'stripe') {
    return { order, notifications: [] };
  }

  if (!input.buyNow) {
    try {
      await Cart.updateOne({ userId: String(user._id) }, { $set: { items: [] } });
    } catch (error) {
      console.error(
        `Order ${orderNumber} was saved, but its cart could not be cleared:`,
        error.message
      );
    }
  }

  let notifications = [];
  try {
    notifications = await dispatchOrderNotifications(order);
  } catch (error) {
    console.error(
      `Order ${orderNumber} was saved, but notification results could not be stored:`,
      error.message
    );
    notifications = (order.notifications || []).map((notification) => ({
      ...notification,
      message: [notification.message, 'The notification result could not be saved to the order.']
        .filter(Boolean)
        .join(' '),
    }));
    order.notifications = notifications;
  }
  return {
    order: normalizeOrder(order),
    notifications,
  };
}

async function createOrder(userId, input) {
  if (input.paymentMethod && input.paymentMethod !== 'cod') {
    throw new AppError('Use the secure payment checkout for online payments.', 400);
  }
  return createOrderRecord(userId, input, 'cod');
}

async function createPendingStripeOrder(userId, input) {
  return createOrderRecord(userId, input, 'stripe');
}

async function confirmStripePayment(orderId, session, expectedUserId) {
  if (!orderStore.UUID_PATTERN.test(orderId || '')) return null;
  const storedOrder = await orderStore.getOrderById(orderId, { admin: true });
  if (!storedOrder) return null;

  const order = normalizeOrder(storedOrder);
  const metadata = session?.metadata || {};
  const expectedAmount = Math.round(order.total * 100);
  if (
    session?.mode !== 'payment' ||
    session.payment_status !== 'paid' ||
    session.client_reference_id !== order.id ||
    metadata.order_id !== order.id ||
    metadata.user_id !== order.userId ||
    (expectedUserId && metadata.user_id !== expectedUserId) ||
    session.currency !== 'inr' ||
    Number(session.amount_total) !== expectedAmount ||
    order.paymentMethod !== 'stripe' ||
    order.paymentReference !== session.id
  ) {
    throw new AppError('Stripe could not verify this order payment.', 400);
  }
  if (order.paymentStatus === 'paid') return order;
  if (order.status !== 'pending_payment' || order.paymentStatus !== 'pending') {
    throw new AppError('This order is no longer awaiting payment.', 409);
  }

  const statusHistory = [
    ...order.statusHistory,
    {
      status: 'confirmed',
      message: STATUS_MESSAGES.confirmed,
      at: new Date().toISOString(),
    },
  ];
  const updatedOrder = await orderStore.updateOrder(
    order.id,
    {
      payment_status: 'paid',
      payment_reference: session.id,
      status: 'confirmed',
      status_history: statusHistory,
    },
    { expectedStatus: 'pending_payment', expectedPaymentStatus: 'pending' }
  );
  if (!updatedOrder) {
    const latestOrder = await orderStore.getOrderById(order.id, { admin: true });
    if (latestOrder?.payment_status === 'paid') return normalizeOrder(latestOrder);
    throw new AppError('Order payment changed in another request. Refresh and retry.', 409);
  }

  try {
    const user = await User.findOne({ supabaseId: order.userId });
    if (user) {
      await Cart.updateOne({ userId: String(user._id) }, { $set: { items: [] } });
    }
  } catch (error) {
    console.error(
      `Paid order ${order.orderNumber} was saved, but its cart could not be cleared:`,
      error.message
    );
  }

  const confirmedOrder = normalizeOrder(updatedOrder);
  try {
    const savedOrder = await dispatchOrderNotifications(confirmedOrder);
    if (savedOrder) {
      confirmedOrder.notifications = savedOrder.notifications || confirmedOrder.notifications;
    }
  } catch (error) {
    console.error(
      `Paid order ${confirmedOrder.orderNumber} was saved, but notifications could not be stored:`,
      error.message
    );
  }
  return confirmedOrder;
}

async function getOrders(userId, { status, admin = false } = {}) {
  const user = admin ? null : await User.findById(userId);
  if (!admin && !user) throw new AppError('Your account could not be found.', 404);
  const supabaseId = user?.supabaseId;
  if (!admin && !orderStore.UUID_PATTERN.test(supabaseId || '')) return [];
  const orders = await orderStore.getOrders({
    userId: supabaseId,
    status: status && ORDER_STATUSES.includes(status) ? status : undefined,
    admin,
  });
  return orders.map(normalizeOrder);
}

async function getOrderById(userId, orderId, admin = false) {
  if (!orderStore.UUID_PATTERN.test(orderId || '')) return null;
  const user = admin ? null : await User.findById(userId);
  if (!admin && (!user || !orderStore.UUID_PATTERN.test(user.supabaseId || ''))) {
    return null;
  }
  const order = await orderStore.getOrderById(orderId, {
    userId: user?.supabaseId,
    admin,
  });
  return order ? normalizeOrder(order) : null;
}

async function updateOrderStatus(orderId, status, tracking = {}) {
  if (!ORDER_STATUSES.includes(status)) {
    throw new AppError('Unsupported order status.', 400);
  }
  if (
    (tracking.message !== undefined && typeof tracking.message !== 'string') ||
    (tracking.location !== undefined && typeof tracking.location !== 'string')
  ) {
    throw new AppError('Tracking message and location must be text.', 400);
  }
  const message = String(tracking.message || STATUS_MESSAGES[status]).trim();
  const location = String(tracking.location || '').trim();
  if (message.length > 240 || location.length > 120) {
    throw new AppError('Tracking message or location exceeds the allowed length.', 400);
  }
  if (!orderStore.UUID_PATTERN.test(orderId || '')) return null;
  const storedOrder = await orderStore.getOrderById(orderId, { admin: true });
  if (!storedOrder) return null;
  const order = normalizeOrder(storedOrder);
  if (order.paymentMethod === 'stripe' && order.paymentStatus !== 'paid') {
    throw new AppError('Complete payment before processing this order.', 409);
  }
  const currentIndex = ORDER_STATUSES.indexOf(order.status);
  const nextIndex = ORDER_STATUSES.indexOf(status);
  if (order.status === 'cancelled' || order.status === 'delivered' || nextIndex <= currentIndex) {
    throw new AppError('Order status cannot move backwards or change after completion.', 409);
  }

  const statusHistory = [
    ...order.statusHistory,
    {
      status,
      message: message || STATUS_MESSAGES[status],
      at: new Date().toISOString(),
      ...(location ? { location } : {}),
    },
  ];
  const updatedOrder = await orderStore.updateOrder(
    orderId,
    { status, status_history: statusHistory },
    { expectedStatus: order.status }
  );
  if (!updatedOrder) {
    throw new AppError('Order status changed in another request. Refresh and retry.', 409);
  }
  const normalizedOrder = normalizeOrder(updatedOrder);
  try {
    const savedOrder = await dispatchStatusNotifications(normalizedOrder);
    if (savedOrder) {
      normalizedOrder.notifications = savedOrder.notifications || normalizedOrder.notifications;
    }
  } catch (error) {
    console.error(
      `Order ${normalizedOrder.orderNumber} status updated, but notification results could not be stored:`,
      error.message
    );
  }
  return normalizedOrder;
}

async function getOrderTracking(userId, orderId, admin = false) {
  const order = await getOrderById(userId, orderId, admin);
  if (!order) return null;
  return {
    orderId: order.id,
    orderNumber: order.orderNumber,
    trackingCode: order.trackingCode,
    status: order.status,
    estimatedDelivery: order.estimatedDelivery,
    statusHistory: order.statusHistory,
    events: order.statusHistory,
  };
}

module.exports = {
  createOrder,
  createPendingStripeOrder,
  confirmStripePayment,
  getOrders,
  getOrderById,
  getOrderTracking,
  retryOrderNotifications,
  updateOrderStatus,
  dispatchOrderNotifications,
  dispatchStatusNotifications,
  dispatchSellerOrderNotifications,
  ORDER_STATUSES,
};
