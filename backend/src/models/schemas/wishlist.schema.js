const mongoose = require('mongoose');

const wishlistSchema = new mongoose.Schema(
  {
    userId: { type: String, required: true, unique: true, index: true },
    productIds: { type: [String], default: [] },
  },
  { timestamps: true }
);

module.exports = wishlistSchema;
