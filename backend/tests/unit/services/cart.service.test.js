jest.mock('../../../src/models/Cart.model', () => {
  const MockCart = jest.fn(function (data) {
    Object.assign(this, data);
    this.save = jest.fn(async () => this);
  });
  MockCart.findOne = jest.fn();
  return MockCart;
});

jest.mock('../../../src/models/Product.model', () => ({
  findOne: jest.fn(),
}));

const Cart = require('../../../src/models/Cart.model');
const Product = require('../../../src/models/Product.model');
const cartService = require('../../../src/services/cart/cart.service');

describe('cart service', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    Product.findOne.mockResolvedValue(null);
  });

  test('uses server product pricing rather than client-provided price', async () => {
    Cart.findOne.mockResolvedValue(null);

    const cart = await cartService.addItem('user-123', {
      productId: 'p-1',
      quantity: 1,
      price: 0.01,
    });

    expect(Cart.findOne).toHaveBeenCalledWith({ userId: 'user-123' });
    expect(cart.items[0]).toMatchObject({
      productId: 'p-1',
      productName: 'AeroFlex Smartwatch',
      price: 249,
      quantity: 1,
    });
  });

  test('rejects quantities above current product stock', async () => {
    Cart.findOne.mockResolvedValue(null);

    await expect(
      cartService.addItem('user-123', { productId: 'p-1', quantity: 25 }),
    ).rejects.toMatchObject({ statusCode: 409 });
  });

  test('scopes cart lookup to the authenticated user id', async () => {
    Cart.findOne.mockResolvedValue({ items: [] });

    await cartService.getCart('user-456');

    expect(Cart.findOne).toHaveBeenCalledWith({ userId: 'user-456' });
  });

  test('loads products from MongoDB when adding them to a cart', async () => {
    Product.findOne.mockResolvedValue({
      _id: '507f1f77bcf86cd799439011',
      name: 'Database product',
      price: 725,
      imageUrl: 'https://example.test/product.png',
      stock: 3,
      sellerName: 'Filnera Store',
    });
    Cart.findOne.mockResolvedValue(null);

    const cart = await cartService.addItem('user-123', {
      productId: '507f1f77bcf86cd799439011',
      quantity: 1,
    });

    expect(Product.findOne).toHaveBeenCalledWith({
      _id: '507f1f77bcf86cd799439011',
      isActive: { $ne: false },
    });
    expect(cart.items[0]).toMatchObject({
      productId: '507f1f77bcf86cd799439011',
      productName: 'Database product',
      price: 725,
    });
  });

  test('uses the server catalog for products shown in the bundled home catalog', async () => {
    Cart.findOne.mockResolvedValue(null);

    const cart = await cartService.addItem('user-123', {
      productId: 'pdf-p01',
      quantity: 1,
      price: 1,
    });

    expect(cart.items[0]).toMatchObject({
      productId: 'pdf-p01',
      productName: 'Astra Wireless Headphones',
      price: 1299,
      quantity: 1,
    });
  });
});
