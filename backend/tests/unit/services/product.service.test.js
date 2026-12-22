jest.mock('../../../src/models/Product.model', () => ({
  countDocuments: jest.fn(),
  find: jest.fn(),
  findOne: jest.fn(),
}));

const Product = require('../../../src/models/Product.model');
const productService = require('../../../src/services/product/product.service');

describe('product service', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  test('uses the starter catalog when the database has no active products', async () => {
    Product.countDocuments.mockResolvedValue(0);

    const result = await productService.getProducts({ page: 1, pageSize: 2 });

    expect(result.items).toHaveLength(2);
    expect(result.items[0]).toMatchObject({
      id: 'p-1',
      name: 'AeroFlex Smartwatch',
      originalPrice: 299,
    });
    expect(result).toMatchObject({ total: 4, page: 1, pageSize: 2 });
    expect(Product.find).not.toHaveBeenCalled();
  });

  test('searches and paginates MongoDB products', async () => {
    const document = {
      _id: '507f1f77bcf86cd799439011',
      name: 'Blue Phone',
      price: 600,
      compareAtPrice: 750,
      category: 'Mobiles',
      stock: 8,
      imageUrl: 'https://example.test/phone.png',
    };
    const query = {
      sort: jest.fn(() => query),
      skip: jest.fn(() => query),
      limit: jest.fn(() => Promise.resolve([document])),
    };
    Product.countDocuments
      .mockResolvedValueOnce(5000)
      .mockResolvedValueOnce(1);
    Product.find.mockReturnValue(query);

    const result = await productService.getProducts({
      query: 'blue.phone',
      category: 'Mobiles',
      page: 2,
      pageSize: 10,
    });

    const filter = Product.find.mock.calls[0][0];
    expect(filter.$or[0].name.source).toBe('blue\\.phone');
    expect(filter.category.source).toBe('^Mobiles$');
    expect(query.skip).toHaveBeenCalledWith(10);
    expect(query.limit).toHaveBeenCalledWith(10);
    expect(result).toMatchObject({
      total: 1,
      page: 2,
      pageSize: 10,
      items: [{
        id: '507f1f77bcf86cd799439011',
        name: 'Blue Phone',
        originalPrice: 750,
      }],
    });
  });
});
