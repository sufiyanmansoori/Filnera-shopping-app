const mongoose = require('mongoose');

const orderItemSchema = new mongoose.Schema(
  {
    productId: { type: String, required: true },
    productName: { type: String, required: true },
    productImage: { type: String, default: '' },
    unitPrice: { type: Number, required: true, min: 0 },
    quantity: { type: Number, required: true, min: 1 },
    variant: { type: String, default: 'Default' },
    seller: { type: String, default: 'Filnera Store' },
    sellerId: { type: String, default: '' },
  },
  { _id: false },
);

const deliveryAddressSchema = new mongoose.Schema(
  {
    name: { type: String, required: true },
    phone: { type: String, required: true },
    house: { type: String, required: true },
    city: { type: String, required: true },
    state: { type: String, required: true },
    pincode: { type: String, required: true },
  },
  { _id: false },
);

const statusEventSchema = new mongoose.Schema(
  {
    status: { type: String, required: true },
    message: { type: String, required: true },
    at: { type: Date, required: true, default: Date.now },
  },
  { _id: false },
);

const notificationSchema = new mongoose.Schema(
  {
    channel: { type: String, enum: ['email', 'sms', 'seller_email'], required: true },
    destination: { type: String, default: '' },
    status: { type: String, enum: ['sent', 'skipped', 'failed'], required: true },
    message: { type: String, default: '' },
    sentAt: { type: Date },
  },
  { _id: false },
);

module.exports = new mongoose.Schema(
  {
    userId: { type: String, required: true, index: true },
    orderNumber: { type: String, required: true, unique: true, index: true },
    items: { type: [orderItemSchema], required: true, validate: (items) => items.length > 0 },
    subtotal: { type: Number, required: true, min: 0 },
    deliveryFee: { type: Number, default: 0, min: 0 },
    discount: { type: Number, default: 0, min: 0 },
    total: { type: Number, required: true, min: 0 },
    paymentMethod: { type: String, required: true, default: 'cod' },
    paymentStatus: { type: String, default: 'pending' },
    paymentReference: { type: String, default: '' },
    shippingAddress: { type: deliveryAddressSchema, required: true },
    contactEmail: { type: String, default: '' },
    smsUpdatesEnabled: { type: Boolean, default: false },
    estimatedDelivery: { type: Date, required: true },
    trackingCode: { type: String, required: true, unique: true },
    status: {
      type: String,
      enum: ['confirmed', 'processing', 'packed', 'shipped', 'out_for_delivery', 'delivered', 'cancelled'],
      default: 'confirmed',
      index: true,
    },
    statusHistory: { type: [statusEventSchema], default: [] },
    notifications: { type: [notificationSchema], default: [] },
    notes: { type: String, default: '' },
  },
  { timestamps: true },
);
