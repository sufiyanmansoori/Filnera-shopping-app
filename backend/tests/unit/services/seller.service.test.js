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
  UUID_PATTERN: /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i,
}));
jest.mock('../../../src/services/supabase/seller-wallet-store.service', () => ({
  getTransactions: jest.fn(),
  getBalanceSummary: jest.fn(),
}));
jest.mock('../../../src/services/order/order.service', () => ({
  getOrderById: jest.fn(),
  updateOrderStatus: jest.fn(),
}));

const Seller = require('../../../src/models/Seller.model');
const Product = require('../../../src/models/Product.model');
const User = require('../../../src/models/User.model');
const orderStore = require('../../../src/services/supabase/order-store.service');
const sellerWalletStore = require('../../../src/services/supabase/seller-wallet-store.service');
const orderService = require('../../../src/services/order/order.service');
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

  test('validates multiple secure product images and variant data', () => {
    const result = sellerService.validateProductInput({
      ...productInput,
      imageUrl: '',
      images: ['https://images.example.com/front.jpg', 'https://images.example.com/side.jpg'],
      variants: [{ size: 'M', color: 'Blue', stock: 3 }],
    });

    expect(result.imageUrl).toBe('https://images.example.com/front.jpg');
    expect(result.images).toHaveLength(2);
    expect(result.variants[0]).toEqual(
      expect.objectContaining({ size: 'M', color: 'Blue', stock: 3, price: 25 })
    );
    expect(() =>
      sellerService.validateProductInput({
        ...productInput,
        images: ['http://images.example.com/front.jpg'],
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

  test('allows seller status changes only for orders made entirely from their shop', async () => {
    Seller.findOne.mockResolvedValue(seller);
    orderService.getOrderById.mockResolvedValue({
      id: 'f0a80123-4567-489a-9abc-123456789abc',
      status: 'confirmed',
      items: [{ sellerId: seller._id }],
    });
    orderService.updateOrderStatus.mockResolvedValue({ status: 'packed' });

    await sellerService.updateOrderStatus('owner-1', 'f0a80123-4567-489a-9abc-123456789abc', {
      status: 'packed',
    });

    expect(orderService.updateOrderStatus).toHaveBeenCalledWith(
      'f0a80123-4567-489a-9abc-123456789abc',
      'packed',
      { message: 'Packed by seller.' }
    );
  });

  test('rejects seller status changes for mixed-seller orders', async () => {
    Seller.findOne.mockResolvedValue(seller);
    orderService.getOrderById.mockResolvedValue({
      status: 'confirmed',
      items: [{ sellerId: seller._id }, { sellerId: 'another-seller' }],
    });

    await expect(
      sellerService.updateOrderStatus('owner-1', 'f0a80123-4567-489a-9abc-123456789abc', {
        status: 'packed',
      })
    ).rejects.toEqual(expect.objectContaining({ statusCode: 409 }));
    expect(orderService.updateOrderStatus).not.toHaveBeenCalled();
  });

  test('requires a carrier tracking ID before an order can be shipped', async () => {
    await expect(
      sellerService.updateOrderStatus('owner-1', 'f0a80123-4567-489a-9abc-123456789abc', {
        status: 'shipped',
      })
    ).rejects.toEqual(expect.objectContaining({ statusCode: 400 }));
    expect(Seller.findOne).not.toHaveBeenCalled();
  });

  test('does not allow a seller to skip the packed state before shipping', async () => {
    Seller.findOne.mockResolvedValue(seller);
    orderService.getOrderById.mockResolvedValue({
      status: 'confirmed',
      items: [{ sellerId: seller._id }],
    });

    await expect(
      sellerService.updateOrderStatus('owner-1', 'f0a80123-4567-489a-9abc-123456789abc', {
        status: 'shipped',
        trackingCode: 'CARRIER-1',
      })
    ).rejects.toEqual(expect.objectContaining({ statusCode: 409 }));
    expect(orderService.updateOrderStatus).not.toHaveBeenCalled();
  });

  test('returns only the authenticated seller wallet summary and transactions', async () => {
    Seller.findOne.mockResolvedValue(seller);
    User.findById.mockResolvedValue({
      supabaseId: 'f0a80123-4567-489a-9abc-123456789abc',
    });
    sellerWalletStore.getBalanceSummary.mockResolvedValue([
      {
        total_earnings: '500.00',
        available_balance: '300.00',
        pending_clearance: '100.00',
      },
    ]);
    sellerWalletStore.getTransactions.mockResolvedValue([
      {
        id: 'transaction-1',
        amount: '100.00',
        type: 'credit',
        status: 'pending',
        description: 'Order FLN-100',
        created_at: '2026-12-22T10:00:00.000Z',
      },
    ]);

    const wallet = await sellerService.getWallet('owner-1');

    expect(sellerWalletStore.getBalanceSummary).toHaveBeenCalledWith(
      'f0a80123-4567-489a-9abc-123456789abc'
    );
    expect(sellerWalletStore.getTransactions).toHaveBeenCalledWith(
      'f0a80123-4567-489a-9abc-123456789abc'
    );
    expect(wallet.summary).toEqual({
      totalEarnings: 500,
      availableBalance: 300,
      pendingClearance: 100,
    });
    expect(wallet.transactions[0]).toEqual(
      expect.objectContaining({ type: 'credit', amount: 100 })
    );
  });

  test('rejects wallet access when the seller has no linked Supabase identity', async () => {
    Seller.findOne.mockResolvedValue(seller);
    User.findById.mockResolvedValue({ supabaseId: '' });

    await expect(sellerService.getWallet('owner-1')).rejects.toEqual(
      expect.objectContaining({ statusCode: 409 })
    );
    expect(sellerWalletStore.getTransactions).not.toHaveBeenCalled();
    expect(sellerWalletStore.getBalanceSummary).not.toHaveBeenCalled();
  });
});
