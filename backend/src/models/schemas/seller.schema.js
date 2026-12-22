const mongoose = require('mongoose');

module.exports = new mongoose.Schema(
  {
    ownerId: { type: String, required: true, unique: true, index: true },
    displayName: { type: String, required: true, trim: true, maxlength: 100 },
    shopName: { type: String, required: true, trim: true, maxlength: 100 },
    email: { type: String, default: '', trim: true, lowercase: true },
    phone: { type: String, required: true, trim: true, maxlength: 24 },
    description: { type: String, default: '', trim: true, maxlength: 1000 },
    status: {
      type: String,
      enum: ['active', 'suspended'],
      default: 'active',
      index: true,
    },
  },
  { timestamps: true }
);
