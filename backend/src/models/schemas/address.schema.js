const mongoose = require('mongoose');

module.exports = new mongoose.Schema(
  {
    userId: { type: String, required: true, index: true },
    label: { type: String, default: 'Home', trim: true, maxlength: 30 },
    name: { type: String, required: true, trim: true, maxlength: 100 },
    phone: { type: String, required: true, trim: true, maxlength: 24 },
    house: { type: String, required: true, trim: true, maxlength: 240 },
    city: { type: String, required: true, trim: true, maxlength: 100 },
    state: { type: String, required: true, trim: true, maxlength: 100 },
    pincode: { type: String, required: true, trim: true, maxlength: 12 },
    country: { type: String, default: 'India', trim: true, maxlength: 80 },
    isDefault: { type: Boolean, default: false },
  },
  { timestamps: true },
);
