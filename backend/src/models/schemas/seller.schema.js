const mongoose = require('mongoose');

module.exports = new mongoose.Schema(
  {
    ownerId: { type: String, required: true, unique: true, index: true },
    displayName: { type: String, required: true, trim: true, maxlength: 100 },
    shopName: { type: String, required: true, trim: true, maxlength: 100 },
    email: { type: String, default: '', trim: true, lowercase: true },
    phone: { type: String, required: true, trim: true, maxlength: 24 },
    description: { type: String, default: '', trim: true, maxlength: 1000 },
    gstNumber: { type: String, default: '', trim: true, uppercase: true, maxlength: 20 },
    returnPolicy: { type: String, default: '', trim: true, maxlength: 2000 },
    pickupAddress: { type: String, default: '', trim: true, maxlength: 500 },
    status: {
      type: String,
      enum: ['active', 'suspended'],
      default: 'active',
      index: true,
    },
  },
  { timestamps: true }
);
