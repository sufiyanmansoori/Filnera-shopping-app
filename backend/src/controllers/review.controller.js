const { successResponse } = require('../utils/response');
const { asyncHandler } = require('../utils/helpers');
const AppError = require('../exceptions/AppError');
const reviewService = require('../services/product/review.service');

module.exports = {
  getReviews: asyncHandler(async (req, res) => {
    const reviews = await reviewService.getReviews(req.params.productId, {
      page: req.query.page,
      pageSize: req.query.page_size || req.query.pageSize,
    });
    if (!reviews) throw new AppError('Product not found.', 404);
    return successResponse(res, 200, reviews, 'Product reviews fetched');
  }),

  createReview: asyncHandler(async (req, res) => {
    const review = await reviewService.createReview(req.user.sub, req.params.productId, req.body);
    return successResponse(res, 201, review, 'Review created');
  }),
};
