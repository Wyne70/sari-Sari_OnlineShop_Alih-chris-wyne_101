const express = require('express');
const router = express.Router();
const StoreController = require('../controllers/StoreController');
const { authenticate, authorize } = require('../middleware/auth');
const { USER_ROLES } = require('../config/constants');

// Public routes
router.get('/', StoreController.getAllStores);
router.get('/:id', StoreController.getStoreById);
router.get('/slug/:slug', StoreController.getStoreBySlug);

// Protected routes
router.use(authenticate);

// Create store
router.post('/', authorize(USER_ROLES.OWNER), StoreController.createStore);

// Update store
router.put('/:id', authorize(USER_ROLES.OWNER, USER_ROLES.ADMIN), StoreController.updateStore);

// Delete store
router.delete('/:id', authorize(USER_ROLES.OWNER, USER_ROLES.ADMIN), StoreController.deleteStore);

// Get store products
router.get('/:id/products', StoreController.getStoreProducts);

// Get store analytics (owner only)
router.get('/:id/analytics', authorize(USER_ROLES.OWNER), StoreController.getStoreAnalytics);

// Toggle store status
router.patch('/:id/toggle-status', authorize(USER_ROLES.OWNER), StoreController.toggleStoreStatus);

module.exports = router;