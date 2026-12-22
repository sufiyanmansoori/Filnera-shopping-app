const User = require('../../models/User.model');
const AppError = require('../../exceptions/AppError');

function toProfile(user) {
  const nameParts = String(user.name || '').trim().split(/\s+/);
  return {
    id: String(user._id),
    firstName: nameParts.shift() || '',
    lastName: nameParts.join(' '),
    fullName: user.name || '',
    email: user.email || '',
    phone: user.phone || '',
  };
}

async function getProfile(userId) {
  const user = await User.findById(userId);
  if (!user) throw new AppError('Your account could not be found.', 404);
  return toProfile(user);
}

async function updateProfile(userId, input) {
  if (!input || typeof input !== 'object' || Array.isArray(input)) {
    throw new AppError('Profile details are required.', 400);
  }
  const user = await User.findById(userId);
  if (!user) throw new AppError('Your account could not be found.', 404);

  const fullName = String(
    input.fullName
      || [input.firstName, input.lastName].filter(Boolean).join(' '),
  ).trim();
  const phone = String(input.phone ?? user.phone ?? '').trim();
  if (fullName.length < 2 || fullName.length > 100) {
    throw new AppError('Name must be between 2 and 100 characters.', 400);
  }
  if (phone.length > 24 || (phone && phone.replace(/\D/g, '').length < 7)) {
    throw new AppError('Enter a valid contact phone number.', 400);
  }

  user.name = fullName;
  user.phone = phone;
  await user.save();
  return toProfile(user);
}

module.exports = { getProfile, updateProfile };
