jest.mock('../../../src/models/User.model', () => ({
  create: jest.fn(),
  findOne: jest.fn(),
}));

const User = require('../../../src/models/User.model');
const authService = require('../../../src/services/auth/auth.service');

describe('Supabase authentication exchange', () => {
  const originalFetch = global.fetch;
  const originalEnv = {
    JWT_SECRET: process.env.JWT_SECRET,
    SUPABASE_URL: process.env.SUPABASE_URL,
    SUPABASE_ANON_KEY: process.env.SUPABASE_ANON_KEY,
    SUPABASE_PUBLISHABLE_KEY: process.env.SUPABASE_PUBLISHABLE_KEY,
  };

  beforeEach(() => {
    jest.clearAllMocks();
    process.env.JWT_SECRET = 'test-jwt-secret';
    process.env.SUPABASE_URL = 'https://project.supabase.co';
    process.env.SUPABASE_ANON_KEY = 'publishable-test-key';
    delete process.env.SUPABASE_PUBLISHABLE_KEY;
    global.fetch = jest.fn().mockResolvedValue({
      ok: true,
      status: 200,
      json: async () => ({
        id: 'supabase-user-1',
        email: 'shopper@example.com',
        email_confirmed_at: '2026-01-01T00:00:00Z',
        user_metadata: { full_name: 'Shopper Name', phone: '+911234567890' },
      }),
    });
  });

  afterAll(() => {
    global.fetch = originalFetch;
    for (const [key, value] of Object.entries(originalEnv)) {
      if (value === undefined) delete process.env[key];
      else process.env[key] = value;
    }
  });

  test('verifies Supabase token and creates a customer API session', async () => {
    User.findOne.mockResolvedValue(null);
    User.create.mockResolvedValue({
      _id: 'mongo-user-1',
      email: 'shopper@example.com',
      name: 'Shopper Name',
      roles: ['customer'],
    });

    const session = await authService.exchangeSupabaseSession('supabase-jwt');

    expect(global.fetch).toHaveBeenCalledWith(
      'https://project.supabase.co/auth/v1/user',
      expect.objectContaining({
        headers: {
          apikey: 'publishable-test-key',
          Authorization: 'Bearer supabase-jwt',
        },
      }),
    );
    expect(User.create).toHaveBeenCalledWith({
      supabaseId: 'supabase-user-1',
      email: 'shopper@example.com',
      name: 'Shopper Name',
      phone: '+911234567890',
      roles: ['customer'],
    });
    expect(session.user.id).toBe('mongo-user-1');
    expect(session.token).toEqual(expect.any(String));
  });

  test('links a confirmed Supabase identity to the matching existing account', async () => {
    const existingUser = {
      _id: 'mongo-user-2',
      email: 'shopper@example.com',
      name: 'Existing Name',
      phone: '',
      roles: ['admin'],
      save: jest.fn().mockResolvedValue(undefined),
    };
    User.findOne
      .mockResolvedValueOnce(null)
      .mockResolvedValueOnce(existingUser);

    const session = await authService.exchangeSupabaseSession('supabase-jwt');

    expect(existingUser.supabaseId).toBe('supabase-user-1');
    expect(existingUser.save).toHaveBeenCalled();
    expect(session.user.roles).toEqual(['admin']);
    expect(User.create).not.toHaveBeenCalled();
  });

  test('rejects invalid Supabase tokens without creating an account', async () => {
    global.fetch.mockResolvedValue({ ok: false, status: 401 });

    await expect(
      authService.exchangeSupabaseSession('invalid-jwt'),
    ).rejects.toMatchObject({ statusCode: 401 });
    expect(User.findOne).not.toHaveBeenCalled();
    expect(User.create).not.toHaveBeenCalled();
  });

  test('does not exchange an unverified email identity', async () => {
    global.fetch.mockResolvedValue({
      ok: true,
      status: 200,
      json: async () => ({
        id: 'supabase-user-1',
        email: 'shopper@example.com',
        user_metadata: { full_name: 'Shopper Name' },
      }),
    });

    await expect(
      authService.exchangeSupabaseSession('unverified-jwt'),
    ).rejects.toMatchObject({ statusCode: 401 });
    expect(User.findOne).not.toHaveBeenCalled();
  });
});
