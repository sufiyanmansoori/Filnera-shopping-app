const mongoose = require('mongoose');
const Review = require('../../models/Review.model');
const Product = require('../../models/Product.model');
const User = require('../../models/User.model');
const productService = require('./product.service');
const AppError = require('../../exceptions/AppError');

async function getReviews(productId, { page = 1, pageSize = 20 } = {}) {
  const product = await productService.getProductById(productId);
  if (!product) return null;

  const currentPage = Math.max(Number.parseInt(page, 10) || 1, 1);
  const limit = Math.min(Math.max(Number.parseInt(pageSize, 10) || 20, 1), 100);
  const filter = { productId };
  const [items, total] = await Promise.all([
    Review.find(filter)
      .sort({ createdAt: -1, _id: -1 })
      .skip((currentPage - 1) * limit)
      .limit(limit)
      .lean(),
    Review.countDocuments(filter),
  ]);
  return {
    items,
    total,
    page: currentPage,
    pageSize: limit,
    rating: product.rating,
    reviewCount: product.reviewCount,
  };
}

async function createReview(userId, productId, input) {
  if (!input || typeof input !== 'object' || Array.isArray(input)) {
    throw new AppError('Review details are required.', 400);
  }
  const rating = Number(input.rating);
  const comment =
    typeof input.comment === 'string'
      ? input.comment.trim()
      : typeof input.review === 'string'
        ? input.review.trim()
        : '';
  const images = input.images === undefined ? [] : input.images;
  if (!Number.isInteger(rating) || rating < 1 || rating > 5) {
    throw new AppError('Rating must be a whole number from 1 to 5.', 400);
  }
  if (comment.length > 2000) {
    throw new AppError('Review text cannot exceed 2000 characters.', 400);
  }
  if (
    !Array.isArray(images) ||
    images.length > 5 ||
    images.some((url) => typeof url !== 'string' || !/^https:\/\/\S+$/i.test(url))
  ) {
    throw new AppError('Review images must be up to five secure HTTPS URLs.', 400);
  }

  const product = await productService.getProductById(productId);
  if (!product) throw new AppError('Product not found.', 404);
  const user = await User.findById(userId);
  if (!user) throw new AppError('Your account could not be found.', 404);

  let review;
  try {
    review = await Review.create({
      productId,
      userId: String(user._id),
      userName: user.name,
      rating,
      review: comment,
      images,
    });
  } catch (error) {
    if (error.code === 11000) {
      throw new AppError('You have already reviewed this product.', 409);
    }
    throw error;
  }

  if (mongoose.isObjectIdOrHexString(productId)) {
    const [aggregate] = await Review.aggregate([
      { $match: { productId } },
      {
        $group: {
          _id: null,
          rating: { $avg: '$rating' },
          reviewCount: { $sum: 1 },
        },
      },
    ]);
    if (aggregate) {
      await Product.updateOne(
        { _id: productId },
        {
          $set: {
            rating: Math.round(aggregate.rating * 10) / 10,
            reviewCount: aggregate.reviewCount,
          },
        }
      );
    }
  }

  return review.toObject();
}

module.exports = { getReviews, createReview };
