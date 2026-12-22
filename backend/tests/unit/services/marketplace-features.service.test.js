jest.mock('../../../src/models/Coupon.model', () => ({
  findOne: jest.fn(),
  find: jest.fn(),
  create: jest.fn(),
}));
jest.mock('../../../src/models/Wishlist.model', () => ({
  findOne: jest.fn(),
  findOneAndUpdate: jest.fn(),
}));
jest.mock('../../../src/models/Review.model', () => ({
  find: jest.fn(),
  countDocuments: jest.fn(),
  create: jest.fn(),
  aggregate: jest.fn(),
}));
jest.mock('../../../src/models/Product.model', () => ({
  updateOne: jest.fn(),
}));
jest.mock('../../../src/models/User.model', () => ({
  findById: jest.fn(),
}));
jest.mock('../../../src/services/product/product.service', () => ({
  getProductById: jest.fn(),
}));

const Coupon = require('../../../src/models/Coupon.model');
const Wishlist = require('../../../src/models/Wishlist.model');
const Review = require('../../../src/models/Review.model');
const Product = require('../../../src/models/Product.model');
const User = require('../../../src/models/User.model');
const productService = require('../../../src/services/product/product.service');
const couponService = require('../../../src/services/cart/coupon.service');
const wishlistService = require('../../../src/services/user/wishlist.service');
const reviewService = require('../../../src/services/product/review.service');

describe('marketplace backend features', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  test('calculates a coupon using its server-side percentage and cap', async () => {
    Coupon.findOne.mockReturnValue({
      lean: jest.fn().mockResolvedValue({
        code: 'FILNERA20',
        discountPercent: 20,
        maxDiscountAmount: 100,
        minOrderValue: 200,
        expiryDate: new Date(Date.now() + 60_000),
      }),
    });

    await expect(couponService.findValidCoupon(' filnera20 ', 1000)).resolves.toMatchObject({
      code: 'FILNERA20',
      discount: 100,
      subtotal: 1000,
      total: 900,
    });
    expect(Coupon.findOne).toHaveBeenCalledWith(
      expect.objectContaining({ code: 'FILNERA20', isActive: true })
    );
  });

  test('returns only known products in the authenticated user wishlist', async () => {
    Wishlist.findOne.mockReturnValue({
      lean: jest.fn().mockResolvedValue({
        userId: 'user-1',
        productIds: ['p-1', 'missing'],
      }),
    });
    productService.getProductById
      .mockResolvedValueOnce({ id: 'p-1', name: 'Headphones' })
      .mockResolvedValueOnce(null);

    await expect(wishlistService.getWishlist('user-1')).resolves.toEqual([
      { id: 'p-1', name: 'Headphones' },
    ]);
  });

  test('creates a review once and refreshes the product rating aggregate', async () => {
    productService.getProductById.mockResolvedValue({
      id: '507f1f77bcf86cd799439011',
      rating: 0,
    });
    User.findById.mockResolvedValue({ _id: 'user-1', name: 'Customer' });
    const savedReview = {
      toObject: () => ({
        productId: '507f1f77bcf86cd799439011',
        userId: 'user-1',
        rating: 5,
      }),
    };
    Review.create.mockResolvedValue(savedReview);
    Review.aggregate.mockResolvedValue([{ rating: 4.5, reviewCount: 2 }]);

    await expect(
      reviewService.createReview('user-1', '507f1f77bcf86cd799439011', {
        rating: 5,
        comment: 'Great quality',
        images: [],
      })
    ).resolves.toMatchObject({ rating: 5, userId: 'user-1' });
    expect(Product.updateOne).toHaveBeenCalledWith(
      { _id: '507f1f77bcf86cd799439011' },
      { $set: { rating: 4.5, reviewCount: 2 } }
    );
  });
});
