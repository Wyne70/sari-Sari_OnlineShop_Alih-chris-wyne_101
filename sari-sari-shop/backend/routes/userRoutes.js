const express = require('express');
const router = express.Router();
const UserController = require('../controllers/UserController');
const { authenticate, authorize } = require('../middleware/auth');
const { USER_ROLES } = require('../config/constants');

// Protected routes
router.use(authenticate);

// Get all users (admin only)
router.get('/', authorize(USER_ROLES.ADMIN), UserController.getAllUsers);

// Get user by ID
router.get('/:id', authorize(USER_ROLES.ADMIN), UserController.getUserById);

// Update user
router.put('/:id', UserController.updateUser);

// Delete user (admin only)
router.delete('/:id', authorize(USER_ROLES.ADMIN), UserController.deleteUser);

// Get user's stores (owner)
router.get('/:id/stores', authorize(USER_ROLES.OWNER, USER_ROLES.ADMIN), UserController.getUserStores);

// Get user's orders
router.get('/:id/orders', UserController.getUserOrders);

module.exports = router;