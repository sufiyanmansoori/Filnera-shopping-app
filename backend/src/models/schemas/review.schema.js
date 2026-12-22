const mongoose = require('mongoose');

const reviewSchema = new mongoose.Schema(
  {
    productId: { type: String, required: true, trim: true, index: true },
    userId: { type: String, required: true, trim: true },
    userName: { type: String, required: true, trim: true, maxlength: 100 },
    rating: { type: Number, required: true, min: 1, max: 5 },
    review: { type: String, trim: true, maxlength: 2000, default: '' },
    images: {
      type: [{ type: String, match: /^https:\/\/\S+$/ }],
      default: [],
      validate: (images) => images.length <= 5,
    },
  },
  { timestamps: true }
);

reviewSchema.index({ productId: 1, userId: 1 }, { unique: true });
reviewSchema.index({ productId: 1, createdAt: -1 });

module.exports = reviewSchema;
