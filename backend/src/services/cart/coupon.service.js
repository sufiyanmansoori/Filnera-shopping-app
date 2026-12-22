const Coupon = require('../../models/Coupon.model');
const AppError = require('../../exceptions/AppError');

async function findValidCoupon(code, subtotal) {
  const normalizedCode = String(code || '')
    .trim()
    .toUpperCase();
  const amount = Number(subtotal);
  if (!normalizedCode) throw new AppError('Enter a coupon code.', 400);
  if (!Number.isFinite(amount) || amount < 0) {
    throw new AppError('Cart subtotal is invalid.', 400);
  }

  const coupon = await Coupon.findOne({
    code: normalizedCode,
    isActive: true,
    expiryDate: { $gt: new Date() },
  }).lean();
  if (!coupon) throw new AppError('This coupon is invalid or has expired.', 404);
  if (amount < coupon.minOrderValue) {
    throw new AppError(`Add items worth ₹${coupon.minOrderValue} to use this coupon.`, 400);
  }

  const percentageDiscount = (amount * coupon.discountPercent) / 100;
  const discount =
    Math.round(
      Math.min(
        percentageDiscount,
        coupon.maxDiscountAmount > 0 ? coupon.maxDiscountAmount : percentageDiscount,
        amount
      ) * 100
    ) / 100;

  return {
    code: coupon.code,
    discountPercent: coupon.discountPercent,
    discount,
    subtotal: amount,
    total: Math.round((amount - discount) * 100) / 100,
    expiryDate: coupon.expiryDate,
  };
}

async function getActiveCoupons() {
  return Coupon.find({
    isActive: true,
    expiryDate: { $gt: new Date() },
  })
    .select('code discountPercent maxDiscountAmount minOrderValue expiryDate')
    .sort({ expiryDate: 1 })
    .lean();
}

async function createCoupon(input) {
  const code = String(input?.code || '')
    .trim()
    .toUpperCase();
  const discountPercent = Number(input?.discountPercent);
  const maxDiscountAmount = Number(input?.maxDiscountAmount || 0);
  const minOrderValue = Number(input?.minOrderValue || 0);
  const expiryDate = new Date(input?.expiryDate);
  if (!/^[A-Z0-9_-]{3,32}$/.test(code)) {
    throw new AppError('Coupon code must be 3 to 32 letters, numbers, _ or -.', 400);
  }
  if (!Number.isInteger(discountPercent) || discountPercent < 1 || discountPercent > 100) {
    throw new AppError('Discount must be a whole percentage from 1 to 100.', 400);
  }
  if (
    !Number.isFinite(maxDiscountAmount) ||
    maxDiscountAmount < 0 ||
    !Number.isFinite(minOrderValue) ||
    minOrderValue < 0
  ) {
    throw new AppError('Coupon amounts must be valid non-negative values.', 400);
  }
  if (Number.isNaN(expiryDate.getTime()) || expiryDate <= new Date()) {
    throw new AppError('Coupon expiry must be a future date.', 400);
  }

  try {
    return await Coupon.create({
      code,
      discountPercent,
      maxDiscountAmount,
      minOrderValue,
      expiryDate,
      isActive: input.isActive !== false,
    });
  } catch (error) {
    if (error.code === 11000) throw new AppError('Coupon code already exists.', 409);
    throw error;
  }
}

module.exports = { findValidCoupon, getActiveCoupons, createCoupon };
