const express = require('express');
const router = express.Router();
const AuthController = require('../controllers/AuthController');
const { authenticate } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const { validateEmail, validatePassword } = require('../utils/validator');
const { body } = require('express-validator');

// Register new user
router.post(
    '/register',
    validate([
        body('email').isEmail().normalizeEmail(),
        body('password').isLength({ min: 8 }),
        body('first_name').notEmpty().trim(),
        body('last_name').notEmpty().trim(),
        body('role').isIn(['buyer', 'owner'])
    ]),
    AuthController.register
);

// Login user
router.post(
    '/login',
    validate([
        body('email').isEmail().normalizeEmail(),
        body('password').notEmpty()
    ]),
    AuthController.login
);

// Refresh token
router.post('/refresh-token', AuthController.refreshToken);

// Logout user
router.post('/logout', authenticate, AuthController.logout);

// Forgot password
router.post(
    '/forgot-password',
    validate([body('email').isEmail().normalizeEmail()]),
    AuthController.forgotPassword
);

// Reset password
router.post(
    '/reset-password',
    validate([
        body('token').notEmpty(),
        body('password').isLength({ min: 8 })
    ]),
    AuthController.resetPassword
);

// Change password
router.post(
    '/change-password',
    authenticate,
    validate([
        body('current_password').notEmpty(),
        body('new_password').isLength({ min: 8 })
    ]),
    AuthController.changePassword
);

// Verify email
router.get('/verify-email/:token', AuthController.verifyEmail);

// Get current user
router.get('/me', authenticate, AuthController.getCurrentUser);

module.exports = router;