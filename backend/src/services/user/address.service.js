const mongoose = require('mongoose');
const Address = require('../../models/Address.model');
const AppError = require('../../exceptions/AppError');

const ADDRESS_FIELDS = [
  'label',
  'name',
  'phone',
  'house',
  'city',
  'state',
  'pincode',
  'country',
];

function validateAddress(input) {
  if (!input || typeof input !== 'object' || Array.isArray(input)) {
    throw new AppError('Address details are required.', 400);
  }
  const address = {
    label: String(input.label || 'Home').trim(),
    name: String(input.name || input.fullName || '').trim(),
    phone: String(input.phone || '').trim(),
    house: String(input.house || input.street || input.addressLine1 || '').trim(),
    city: String(input.city || '').trim(),
    state: String(input.state || '').trim(),
    pincode: String(input.pincode || input.postalCode || input.pinCode || '').trim(),
    country: String(input.country || 'India').trim(),
  };
  const missing = ADDRESS_FIELDS.filter((field) => !address[field]);
  if (missing.some((field) => field !== 'label' && field !== 'country')) {
    throw new AppError('Complete the name, phone and full delivery address.', 400);
  }
  if (address.phone.length < 7 || address.phone.length > 24) {
    throw new AppError('Enter a valid phone number.', 400);
  }
  if (address.pincode.length < 4 || address.pincode.length > 12) {
    throw new AppError('Enter a valid postal code.', 400);
  }
  return address;
}

function serializeAddress(address) {
  const value = typeof address.toObject === 'function'
    ? address.toObject()
    : address;
  return { ...value, id: String(value._id || value.id) };
}

async function getAddresses(userId) {
  const addresses = await Address.find({ userId: String(userId) })
    .sort({ isDefault: -1, createdAt: -1 });
  return addresses.map(serializeAddress);
}

async function createAddress(userId, input) {
  const existingCount = await Address.countDocuments({ userId: String(userId) });
  if (existingCount >= 20) {
    throw new AppError('You can save up to 20 delivery addresses.', 409);
  }
  const addressData = validateAddress(input);
  const address = await Address.create({
    ...addressData,
    userId: String(userId),
    isDefault: existingCount === 0 || input.isDefault === true,
  });
  if (address.isDefault) {
    await Address.updateMany(
      { userId: String(userId), _id: { $ne: address._id } },
      { $set: { isDefault: false } },
    );
  }
  return serializeAddress(address);
}

async function updateAddress(userId, addressId, input) {
  if (!mongoose.isObjectIdOrHexString(addressId)) {
    throw new AppError('Address not found.', 404);
  }
  const addressData = validateAddress(input);
  const address = await Address.findOneAndUpdate(
    { _id: addressId, userId: String(userId) },
    { $set: addressData },
    { new: true, runValidators: true },
  );
  if (!address) throw new AppError('Address not found.', 404);
  return serializeAddress(address);
}

async function setDefaultAddress(userId, addressId) {
  if (!mongoose.isObjectIdOrHexString(addressId)) {
    throw new AppError('Address not found.', 404);
  }
  const filter = { _id: addressId, userId: String(userId) };
  const address = await Address.findOne(filter);
  if (!address) throw new AppError('Address not found.', 404);
  await Address.updateMany(
    { userId: String(userId) },
    { $set: { isDefault: false } },
  );
  address.isDefault = true;
  await address.save();
  return serializeAddress(address);
}

async function removeAddress(userId, addressId) {
  if (!mongoose.isObjectIdOrHexString(addressId)) {
    throw new AppError('Address not found.', 404);
  }
  const address = await Address.findOneAndDelete({
    _id: addressId,
    userId: String(userId),
  });
  if (!address) throw new AppError('Address not found.', 404);

  if (address.isDefault) {
    const nextDefault = await Address.findOne({ userId: String(userId) })
      .sort({ createdAt: -1 });
    if (nextDefault) {
      nextDefault.isDefault = true;
      await nextDefault.save();
    }
  }
  return getAddresses(userId);
}

module.exports = {
  getAddresses,
  createAddress,
  updateAddress,
  setDefaultAddress,
  removeAddress,
  validateAddress,
};
