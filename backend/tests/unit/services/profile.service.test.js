jest.mock('../../../src/models/User.model', () => ({
  findById: jest.fn(),
}));

const User = require('../../../src/models/User.model');
const profileService = require('../../../src/services/user/profile.service');

describe('profile service', () => {
  beforeEach(() => jest.clearAllMocks());

  test('returns only profile details stored for the user', async () => {
    User.findById.mockResolvedValue({
      _id: 'user-123',
      name: 'Aisha Rahman',
      email: 'aisha@example.com',
      phone: '+919876543210',
    });

    await expect(profileService.getProfile('user-123')).resolves.toEqual({
      id: 'user-123',
      firstName: 'Aisha',
      lastName: 'Rahman',
      fullName: 'Aisha Rahman',
      email: 'aisha@example.com',
      phone: '+919876543210',
    });
  });

  test('persists validated name and phone changes', async () => {
    const user = {
      name: 'Aisha Rahman',
      email: 'aisha@example.com',
      phone: '',
      save: jest.fn().mockResolvedValue(undefined),
    };
    User.findById.mockResolvedValue(user);

    await expect(
      profileService.updateProfile('user-123', {
        firstName: 'Nina',
        lastName: 'Shah',
        phone: '+919876543210',
      }),
    ).resolves.toMatchObject({
      fullName: 'Nina Shah',
      firstName: 'Nina',
      lastName: 'Shah',
      phone: '+919876543210',
    });
    expect(user.name).toBe('Nina Shah');
    expect(user.phone).toBe('+919876543210');
    expect(user.save).toHaveBeenCalledTimes(1);
  });

  test('rejects invalid names without saving user data', async () => {
    const user = {
      name: 'Aisha Rahman',
      phone: '',
      save: jest.fn(),
    };
    User.findById.mockResolvedValue(user);

    await expect(
      profileService.updateProfile('user-123', { fullName: ' ' }),
    ).rejects.toMatchObject({ statusCode: 400 });
    expect(user.save).not.toHaveBeenCalled();
  });
});
