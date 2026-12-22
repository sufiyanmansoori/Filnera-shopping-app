jest.mock('../../../src/models/Product.model', () => ({
  bulkWrite: jest.fn(),
}));

const Product = require('../../../src/models/Product.model');
const {
  run,
  generateProducts,
  PRODUCT_COUNT,
} = require('../../../src/database/seeds/products.seed');

describe('product seed', () => {
  beforeEach(() => jest.clearAllMocks());

  test('generates exactly 5,000 deterministic products with unique SKUs', () => {
    const products = generateProducts();

    expect(PRODUCT_COUNT).toBe(5000);
    expect(products).toHaveLength(5000);
    expect(new Set(products.map((product) => product.sku)).size).toBe(5000);
    expect(products[0]).toMatchObject({
      sku: 'FIL-00001',
      category: 'Mobiles',
      isActive: true,
    });
  });

  test('upserts products by SKU without deleting existing records', async () => {
    Product.bulkWrite.mockResolvedValue({ upsertedCount: 5000, modifiedCount: 0 });

    const result = await run();
    const operations = Product.bulkWrite.mock.calls[0][0];

    expect(result).toEqual({ requested: 5000, inserted: 5000, updated: 0 });
    expect(operations).toHaveLength(5000);
    expect(operations[0]).toEqual({
      updateOne: {
        filter: { sku: 'FIL-00001' },
        update: { $set: expect.objectContaining({ sku: 'FIL-00001' }) },
        upsert: true,
      },
    });
    expect(operations.some((operation) => operation.deleteOne)).toBe(false);
  });
});
