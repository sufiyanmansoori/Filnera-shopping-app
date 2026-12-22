jest.mock('../../../src/models/User.model', () => ({
  exists: jest.fn(),
  create: jest.fn(),
  findOne: jest.fn(),
}));

const bcrypt = require('bcryptjs');
const User = require('../../../src/models/User.model');
const { verifyToken } = require('../../../src/utils/jwt');
const authService = require('../../../src/services/auth/auth.service');

describe('auth service', () => {
  beforeAll(() => {
    process.env.JWT_SECRET = 'unit-test-secret-that-is-not-for-production';
  });

  beforeEach(() => jest.clearAllMocks());

  test('registers a normalized email and only returns a signed customer session', async () => {
    User.exists.mockResolvedValue(null);
    User.create.mockImplementation(async (data) => ({
      ...data,
      _id: { toString: () => 'user-123' },
    }));

    const session = await authService.register({
      fullName: ' Test Shopper ',
      email: ' SHOPPER@example.com ',
      password: 'secure-password',
      phone: '1234567890',
    });

    expect(session.user).toEqual({
      id: 'user-123',
      email: 'shopper@example.com',
      phone: '1234567890',
      fullName: 'Test Shopper',
      roles: ['customer'],
    });
    const stored = User.create.mock.calls[0][0];
    expect(stored.password).not.toBe('secure-password');
    expect(await bcrypt.compare('secure-password', stored.password)).toBe(true);
    expect(verifyToken(session.token).sub).toBe('user-123');
  });

  test('rejects duplicate registrations', async () => {
    User.exists.mockResolvedValue({ _id: 'existing' });

    await expect(
      authService.register({
        name: 'Shopper',
        email: 'shopper@example.com',
        password: 'secure-password',
      })
    ).rejects.toMatchObject({ statusCode: 409 });
    expect(User.create).not.toHaveBeenCalled();
  });

  test('rejects incorrect credentials without disclosing account existence', async () => {
    const password = await bcrypt.hash('correct-password', 4);
    User.findOne.mockReturnValue({
      select: jest.fn().mockResolvedValue({
        _id: { toString: () => 'user-123' },
        email: 'shopper@example.com',
        name: 'Shopper',
        roles: ['customer'],
        password,
      }),
    });

    await expect(
      authService.login({
        email: 'shopper@example.com',
        password: 'incorrect-password',
      })
    ).rejects.toMatchObject({ statusCode: 401, message: 'Invalid email or password' });
  });

  test('rejects password login for accounts authenticated only through Supabase', async () => {
    User.findOne.mockReturnValue({
      select: jest.fn().mockResolvedValue({
        _id: { toString: () => 'user-123' },
        email: 'shopper@example.com',
        name: 'Shopper',
        roles: ['customer'],
      }),
    });

    await expect(
      authService.login({
        email: 'shopper@example.com',
        password: 'some-password',
      })
    ).rejects.toMatchObject({
      statusCode: 401,
      message: 'Invalid email or password',
    });
  });

  test('exchanges a verified phone-only Supabase session for a backend account', async () => {
    const originalFetch = global.fetch;
    const originalUrl = process.env.SUPABASE_URL;
    const originalKey = process.env.SUPABASE_ANON_KEY;
    process.env.SUPABASE_URL = 'https://auth.example.test';
    process.env.SUPABASE_ANON_KEY = 'public-test-key';
    global.fetch = jest.fn().mockResolvedValue({
      ok: true,
      json: async () => ({
        id: 'supabase-phone-user',
        phone: '+919628190680',
        phone_confirmed_at: '2026-12-21T10:00:00.000Z',
        user_metadata: {},
      }),
    });

    User.findOne.mockResolvedValue(null);
    User.create.mockImplementation(async (data) => ({
      ...data,
      _id: { toString: () => 'phone-user-1' },
    }));

    try {
      const session = await authService.exchangeSupabaseSession('verified-token');

      expect(session.user).toMatchObject({
        id: 'phone-user-1',
        email: '',
        phone: '+919628190680',
      });
      expect(User.create).toHaveBeenCalledWith(
        expect.objectContaining({
          supabaseId: 'supabase-phone-user',
          phone: '+919628190680',
          roles: ['customer'],
        })
      );
      expect(User.create.mock.calls[0][0]).not.toHaveProperty('email');
    } finally {
      global.fetch = originalFetch;
      if (originalUrl === undefined) delete process.env.SUPABASE_URL;
      else process.env.SUPABASE_URL = originalUrl;
      if (originalKey === undefined) delete process.env.SUPABASE_ANON_KEY;
      else process.env.SUPABASE_ANON_KEY = originalKey;
    }
  });

  test('rejects unverified phone-only Supabase accounts', async () => {
    const originalFetch = global.fetch;
    const originalUrl = process.env.SUPABASE_URL;
    const originalKey = process.env.SUPABASE_ANON_KEY;
    process.env.SUPABASE_URL = 'https://auth.example.test';
    process.env.SUPABASE_ANON_KEY = 'public-test-key';
    global.fetch = jest.fn().mockResolvedValue({
      ok: true,
      json: async () => ({
        id: 'supabase-phone-user',
        phone: '+919628190680',
        user_metadata: {},
      }),
    });

    try {
      await expect(authService.exchangeSupabaseSession('unverified-token')).rejects.toMatchObject({
        statusCode: 401,
        message: 'Verify your phone number or email before signing in',
      });
      expect(User.create).not.toHaveBeenCalled();
    } finally {
      global.fetch = originalFetch;
      if (originalUrl === undefined) delete process.env.SUPABASE_URL;
      else process.env.SUPABASE_URL = originalUrl;
      if (originalKey === undefined) delete process.env.SUPABASE_ANON_KEY;
      else process.env.SUPABASE_ANON_KEY = originalKey;
    }
  });
});
