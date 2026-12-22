const { successResponse } = require('../../utils/response');
const { asyncHandler } = require('../../utils/helpers');
const AppError = require('../../exceptions/AppError');
const couponService = require('../../services/cart/coupon.service');

module.exports = {
  getCoupons: asyncHandler(async (_req, res) => {
    const items = await couponService.getActiveCoupons();
    return successResponse(res, 200, { items }, 'Coupons fetched');
  }),

  applyCoupon: asyncHandler(async (req, res) => {
    const result = await couponService.findValidCoupon(req.body?.code, req.body?.cartTotal);
    return successResponse(res, 200, result, 'Coupon validated');
  }),

  createCoupon: asyncHandler(async (req, res) => {
    if (!Array.isArray(req.user.roles) || !req.user.roles.includes('admin')) {
      throw new AppError('Admin access required.', 403);
    }
    const coupon = await couponService.createCoupon(req.body);
    return successResponse(res, 201, coupon, 'Coupon created');
  }),
};
