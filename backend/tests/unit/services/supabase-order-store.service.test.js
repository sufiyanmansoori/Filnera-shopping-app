const orderStore = require('../../../src/services/supabase/order-store.service');

describe('Supabase order store', () => {
  const savedEnvironment = {};
  const originalFetch = global.fetch;

  beforeEach(() => {
    savedEnvironment.url = process.env.SUPABASE_URL;
    savedEnvironment.serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
    process.env.SUPABASE_URL = 'https://filnera.example.test/';
    process.env.SUPABASE_SERVICE_ROLE_KEY = 'service-role-test-key';
    global.fetch = jest.fn();
  });

  afterEach(() => {
    if (savedEnvironment.url === undefined) delete process.env.SUPABASE_URL;
    else process.env.SUPABASE_URL = savedEnvironment.url;
    if (savedEnvironment.serviceKey === undefined) {
      delete process.env.SUPABASE_SERVICE_ROLE_KEY;
    } else {
      process.env.SUPABASE_SERVICE_ROLE_KEY = savedEnvironment.serviceKey;
    }
    global.fetch = originalFetch;
  });

  test('creates an order and its line items through the atomic RPC', async () => {
    global.fetch.mockResolvedValue({
      ok: true,
      status: 200,
      text: async () =>
        JSON.stringify({
          id: 'd0a80123-4567-489a-9abc-123456789abc',
          order_items: [],
        }),
    });

    await expect(
      orderStore.createOrderWithItems({ order_number: 'FLN-TEST' }, [
        { product_id: 'mongo-product-id', quantity: 1 },
      ])
    ).resolves.toMatchObject({
      id: 'd0a80123-4567-489a-9abc-123456789abc',
      order_items: [],
    });

    const [url, options] = global.fetch.mock.calls[0];
    expect(url.toString()).toBe('https://filnera.example.test/rest/v1/rpc/create_order_with_items');
    expect(options.headers).toMatchObject({
      apikey: 'service-role-test-key',
      Authorization: 'Bearer service-role-test-key',
    });
    expect(JSON.parse(options.body)).toEqual({
      order_data: { order_number: 'FLN-TEST' },
      item_data: [{ product_id: 'mongo-product-id', quantity: 1 }],
    });
  });

  test('filters seller order requests to the seller line items', async () => {
    global.fetch.mockResolvedValue({
      ok: true,
      status: 200,
      text: async () => '[]',
    });

    await orderStore.getSellerOrders('seller-id');

    const url = new URL(global.fetch.mock.calls[0][0]);
    expect(url.pathname).toBe('/rest/v1/orders');
    expect(url.searchParams.get('order_items.seller_id')).toBe('eq.seller-id');
    expect(url.searchParams.get('select')).toBe('*,order_items!inner(*)');
  });

  test('scopes customer order lists to the linked Supabase user', async () => {
    global.fetch.mockResolvedValue({
      ok: true,
      status: 200,
      text: async () => '[]',
    });

    await orderStore.getOrders({ userId: 'customer-auth-id' });

    const url = new URL(global.fetch.mock.calls[0][0]);
    expect(url.searchParams.get('user_id')).toBe('eq.customer-auth-id');
  });

  test('uses the expected current status to prevent concurrent status rewrites', async () => {
    global.fetch.mockResolvedValue({
      ok: true,
      status: 200,
      text: async () => '[]',
    });

    await orderStore.updateOrder(
      'd0a80123-4567-489a-9abc-123456789abc',
      { status: 'shipped' },
      { expectedStatus: 'packed' }
    );

    const [requestUrl, options] = global.fetch.mock.calls[0];
    const url = new URL(requestUrl);
    expect(url.searchParams.get('status')).toBe('eq.packed');
    expect(options.method).toBe('PATCH');
    expect(JSON.parse(options.body).status).toBe('shipped');
  });

  test('fails explicitly when the private service-role key is missing', async () => {
    delete process.env.SUPABASE_SERVICE_ROLE_KEY;

    await expect(orderStore.getOrders({ userId: 'user-id' })).rejects.toMatchObject({
      statusCode: 503,
    });
    expect(global.fetch).not.toHaveBeenCalled();
  });

  test('explains when the Supabase order-creation RPC has not been installed', async () => {
    global.fetch.mockResolvedValue({
      ok: false,
      status: 404,
      json: async () => ({ code: 'PGRST202' }),
    });

    await expect(orderStore.createOrderWithItems({}, [])).rejects.toMatchObject({
      statusCode: 503,
      message: expect.stringContaining('Run the orders migration'),
    });
  });
});
