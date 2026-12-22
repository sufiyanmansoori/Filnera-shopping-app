const { successResponse } = require('../../utils/response');
const { asyncHandler } = require('../../utils/helpers');
const profileService = require('../../services/user/profile.service');

module.exports = {
  getProfile: asyncHandler(async (req, res) => {
    const user = await profileService.getProfile(req.user.sub);
    return successResponse(res, 200, { user }, 'Profile retrieved');
  }),
  updateProfile: asyncHandler(async (req, res) => {
    const user = await profileService.updateProfile(req.user.sub, req.body);
    return successResponse(res, 200, { user }, 'Profile updated');
  }),
};
