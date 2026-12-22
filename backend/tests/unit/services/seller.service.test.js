jest.mock('../../../src/models/Seller.model', () => ({
  create: jest.fn(),
  findOne: jest.fn(),
}));
jest.mock('../../../src/models/Product.model', () => ({
  countDocuments: jest.fn(),
  create: jest.fn(),
  find: jest.fn(),
  findOneAndUpdate: jest.fn(),
  updateMany: jest.fn(),
}));
jest.mock('../../../src/models/User.model', () => ({
  findById: jest.fn(),
}));
jest.mock('../../../src/services/supabase/order-store.service', () => ({
  getSellerOrders: jest.fn(),
}));

const Seller = require('../../../src/models/Seller.model');
const Product = require('../../../src/models/Product.model');
const User = require('../../../src/models/User.model');
const orderStore = require('../../../src/services/supabase/order-store.service');
const sellerService = require('../../../src/services/seller/seller.service');

const seller = {
  _id: '507f1f77bcf86cd799439011',
  ownerId: 'owner-1',
  shopName: 'Filnera Seller Shop',
  status: 'active',
};

const productInput = {
  name: 'Desk lamp',
  description: 'LED lamp',
  category: 'Home',
  imageUrl: 'https://images.example.com/lamp.jpg',
  price: 25,
  compareAtPrice: 30,
  stock: 7,
};

describe('seller service', () => {
  beforeEach(() => jest.clearAllMocks());

  test('creates an owner-bound seller profile and grants seller role', async () => {
    const user = {
      _id: 'owner-1',
      email: 'seller@example.com',
      roles: ['customer'],
      save: jest.fn().mockResolvedValue(undefined),
    };
    User.findById.mockResolvedValue(user);
    Seller.findOne.mockResolvedValue(null);
    Seller.create.mockImplementation(async (value) => ({
      ...value,
      _id: seller._id,
    }));

    const result = await sellerService.registerSeller('owner-1', {
      displayName: 'Seller Name',
      shopName: 'Seller Shop',
      phone: '+911234567890',
    });

    expect(Seller.create).toHaveBeenCalledWith(
      expect.objectContaining({
        ownerId: 'owner-1',
        email: 'seller@example.com',
        shopName: 'Seller Shop',
        status: 'active',
      })
    );
    expect(user.roles).toEqual(['customer', 'seller']);
    expect(user.save).toHaveBeenCalled();
    expect(result.id).toBe(seller._id);
  });

  test('allows phone-only users to register a seller profile without an email', async () => {
    const user = {
      _id: 'owner-phone-1',
      phone: '+919628190680',
      roles: ['customer'],
      save: jest.fn().mockResolvedValue(undefined),
    };
    User.findById.mockResolvedValue(user);
    Seller.findOne.mockResolvedValue(null);
    Seller.create.mockImplementation(async (value) => ({
      ...value,
      _id: seller._id,
    }));

    await sellerService.registerSeller('owner-phone-1', {
      displayName: 'Phone Seller',
      shopName: 'Phone Shop',
      phone: '+919628190680',
    });

    expect(Seller.create).toHaveBeenCalledWith(expect.objectContaining({ email: '' }));
  });

  test('creates products only under the authenticated seller identity', async () => {
    Seller.findOne.mockResolvedValue(seller);
    Product.create.mockImplementation(async (value) => ({
      ...value,
      _id: '507f1f77bcf86cd799439012',
    }));

    await sellerService.createProduct('owner-1', productInput);

    expect(Product.create).toHaveBeenCalledWith(
      expect.objectContaining({
        name: 'Desk lamp',
        sellerId: seller._id,
        sellerName: seller.shopName,
        isActive: true,
        isFeatured: false,
      })
    );
  });

  test('does not allow a seller to modify another seller product', async () => {
    Seller.findOne.mockResolvedValue(seller);
    Product.findOneAndUpdate.mockResolvedValue(null);

    const result = await sellerService.updateProduct(
      'owner-1',
      '507f1f77bcf86cd799439012',
      productInput
    );

    expect(result).toBeNull();
    expect(Product.findOneAndUpdate).toHaveBeenCalledWith(
      { _id: '507f1f77bcf86cd799439012', sellerId: seller._id },
      { $set: expect.objectContaining({ name: 'Desk lamp' }) },
      { new: true, runValidators: true }
    );
  });

  test('rejects invalid prices and non-HTTPS product image URLs', async () => {
    expect(() => sellerService.validateProductInput({ ...productInput, price: -1 })).toThrow(
      expect.objectContaining({ statusCode: 400 })
    );
    expect(() =>
      sellerService.validateProductInput({
        ...productInput,
        imageUrl: 'http://images.example.com/lamp.jpg',
      })
    ).toThrow(expect.objectContaining({ statusCode: 400 }));
  });

  test("returns only this seller's order items and calculates their subtotal", async () => {
    Seller.findOne.mockResolvedValue(seller);
    orderStore.getSellerOrders.mockResolvedValue([
      {
        id: 'f0a80123-4567-489a-9abc-123456789abc',
        order_number: 'FLN-TEST',
        status: 'confirmed',
        total: 130,
        created_at: '2026-12-20T10:00:00.000Z',
        estimated_delivery: '2026-12-25T10:00:00.000Z',
        tracking_code: 'TRK-TEST-001',
        shipping_address: {
          name: 'Customer',
          house: '12 Main Street',
          city: 'Springfield',
        },
        contact_email: 'customer@example.test',
        notifications: [
          {
            channel: 'email',
            destination: 'customer@example.test',
          },
        ],
        order_items: [
          {
            seller_id: seller._id,
            product_name: 'Desk lamp',
            unit_price: 25,
            quantity: 2,
          },
          {
            seller_id: 'another-seller',
            product_name: 'Book',
            unit_price: 80,
            quantity: 1,
          },
        ],
      },
    ]);

    const [sellerOrder] = await sellerService.getOrders('owner-1');

    expect(orderStore.getSellerOrders).toHaveBeenCalledWith(seller._id);
    expect(sellerOrder.items).toHaveLength(1);
    expect(sellerOrder.items[0].productName).toBe('Desk lamp');
    expect(sellerOrder.total).toBe(50);
    expect(sellerOrder.orderNumber).toBe('FLN-TEST');
    expect(sellerOrder.status).toBe('confirmed');
    expect(sellerOrder.estimatedDelivery).toBe('2026-12-25T10:00:00.000Z');
    expect(sellerOrder.trackingCode).toBe('TRK-TEST-001');
    expect(sellerOrder).not.toHaveProperty('contact_email');
    expect(sellerOrder).not.toHaveProperty('notifications');
  });
});
