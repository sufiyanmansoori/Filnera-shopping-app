const express = require('express');
const { authController } = require('../../controllers');
const router = express.Router();
router.post('/register', authController.register);
router.post('/login', authController.login);
router.post('/supabase', authController.exchangeSupabaseSession);
router.post('/logout', authController.logout);
module.exports = router;
