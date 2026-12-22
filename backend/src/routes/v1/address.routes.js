const express = require('express');
const { addressController } = require('../../controllers');
const { authMiddleware } = require('../../middleware');

const router = express.Router();
router.use(authMiddleware);
router.get('/', addressController.getAddresses);
router.post('/', addressController.createAddress);
router.put('/:id', addressController.updateAddress);
router.patch('/:id/default', addressController.setDefaultAddress);
router.delete('/:id', addressController.removeAddress);

module.exports = router;
