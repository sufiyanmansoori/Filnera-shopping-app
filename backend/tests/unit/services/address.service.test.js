jest.mock('../../../src/models/Address.model', () => ({
  countDocuments: jest.fn(),
  create: jest.fn(),
  find: jest.fn(),
  findOne: jest.fn(),
  findOneAndDelete: jest.fn(),
  findOneAndUpdate: jest.fn(),
  updateMany: jest.fn(),
}));

const Address = require('../../../src/models/Address.model');
const addressService = require('../../../src/services/user/address.service');

const addressInput = {
  label: 'Home',
  name: 'Customer',
  phone: '+15555550123',
  house: '12 Main Street',
  city: 'Springfield',
  state: 'CA',
  pincode: '90210',
  country: 'USA',
};

describe('account address service', () => {
  beforeEach(() => jest.clearAllMocks());

  test('saves the first address as default for its account', async () => {
    Address.countDocuments.mockResolvedValue(0);
    Address.create.mockImplementation(async (value) => ({
      ...value,
      _id: '507f1f77bcf86cd799439011',
    }));

    const saved = await addressService.createAddress('user-1', addressInput);

    expect(Address.countDocuments).toHaveBeenCalledWith({ userId: 'user-1' });
    expect(Address.create).toHaveBeenCalledWith(
      expect.objectContaining({
        ...addressInput,
        userId: 'user-1',
        isDefault: true,
      }),
    );
    expect(saved).toMatchObject({
      id: '507f1f77bcf86cd799439011',
      isDefault: true,
    });
  });

  test('scopes address reads to the authenticated account and sorts default first', async () => {
    const query = { sort: jest.fn().mockResolvedValue([]) };
    Address.find.mockReturnValue(query);

    await addressService.getAddresses('user-1');

    expect(Address.find).toHaveBeenCalledWith({ userId: 'user-1' });
    expect(query.sort).toHaveBeenCalledWith({ isDefault: -1, createdAt: -1 });
  });

  test('rejects incomplete delivery addresses before saving', async () => {
    Address.countDocuments.mockResolvedValue(0);

    await expect(addressService.createAddress('user-1', {
      ...addressInput,
      phone: '',
    })).rejects.toMatchObject({ statusCode: 400 });
    expect(Address.create).not.toHaveBeenCalled();
  });

  test("prevents updating another account's address", async () => {
    Address.findOneAndUpdate.mockResolvedValue(null);

    await expect(addressService.updateAddress(
      'user-1',
      '507f1f77bcf86cd799439011',
      addressInput,
    )).rejects.toMatchObject({ statusCode: 404 });
    expect(Address.findOneAndUpdate).toHaveBeenCalledWith(
      {
        _id: '507f1f77bcf86cd799439011',
        userId: 'user-1',
      },
      { $set: addressInput },
      { new: true, runValidators: true },
    );
  });

  test('makes only the selected account address the default', async () => {
    const address = {
      _id: '507f1f77bcf86cd799439011',
      isDefault: false,
      save: jest.fn().mockResolvedValue(undefined),
    };
    Address.findOne.mockResolvedValue(address);
    Address.updateMany.mockResolvedValue({ modifiedCount: 1 });

    await addressService.setDefaultAddress(
      'user-1',
      '507f1f77bcf86cd799439011',
    );

    expect(Address.findOne).toHaveBeenCalledWith({
      _id: '507f1f77bcf86cd799439011',
      userId: 'user-1',
    });
    expect(Address.updateMany).toHaveBeenCalledWith(
      { userId: 'user-1' },
      { $set: { isDefault: false } },
    );
    expect(address.isDefault).toBe(true);
    expect(address.save).toHaveBeenCalled();
  });

  test('selects a replacement default when the current default is deleted', async () => {
    const replacement = {
      isDefault: false,
      save: jest.fn().mockResolvedValue(undefined),
    };
    const query = { sort: jest.fn().mockResolvedValue(replacement) };
    Address.findOneAndDelete.mockResolvedValue({ isDefault: true });
    Address.findOne.mockReturnValue(query);
    Address.find.mockReturnValue({ sort: jest.fn().mockResolvedValue([]) });

    await addressService.removeAddress(
      'user-1',
      '507f1f77bcf86cd799439011',
    );

    expect(Address.findOneAndDelete).toHaveBeenCalledWith({
      _id: '507f1f77bcf86cd799439011',
      userId: 'user-1',
    });
    expect(query.sort).toHaveBeenCalledWith({ createdAt: -1 });
    expect(replacement.isDefault).toBe(true);
    expect(replacement.save).toHaveBeenCalled();
  });
});
