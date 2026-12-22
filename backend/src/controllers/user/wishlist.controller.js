const { successResponse } = require('../../utils/response');
const { asyncHandler } = require('../../utils/helpers');
const AppError = require('../../exceptions/AppError');
const wishlistService = require('../../services/user/wishlist.service');

module.exports = {
  getWishlist: asyncHandler(async (req, res) => {
    const items = await wishlistService.getWishlist(req.user.sub);
    return successResponse(res, 200, { items }, 'Wishlist fetched');
  }),

  addItem: asyncHandler(async (req, res) => {
    const productId = String(req.body?.productId || '').trim();
    if (!productId) throw new AppError('A product ID is required.', 400);
    const result = await wishlistService.addItem(req.user.sub, productId);
    if (!result) throw new AppError('Product not found.', 404);
    return successResponse(res, 200, result, 'Product added to wishlist');
  }),

  removeItem: asyncHandler(async (req, res) => {
    const productId = String(req.params.productId || '').trim();
    if (!productId) throw new AppError('A product ID is required.', 400);
    const wishlist = await wishlistService.removeItem(req.user.sub, productId);
    return successResponse(res, 200, wishlist, 'Product removed from wishlist');
  }),
};
