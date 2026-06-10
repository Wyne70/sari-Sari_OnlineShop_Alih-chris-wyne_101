const express = require('express');
const router = express.Router();

// Import route modules
const authRoutes = require('./authRoutes');
const userRoutes = require('./userRoutes');
const storeRoutes = require('./storeRoutes');
const productRoutes = require('./productRoutes');
const cartRoutes = require('./cartRoutes');
const orderRoutes = require('./orderRoutes');
const paymentRoutes = require('./paymentRoutes');
const notificationRoutes = require('./notificationRoutes');
const syncRoutes = require('./syncRoutes');
const uploadRoutes = require('./uploadRoutes');

// Register routes
router.use('/auth', authRoutes);
router.use('/users', userRoutes);
router.use('/stores', storeRoutes);
router.use('/products', productRoutes);
router.use('/cart', cartRoutes);
router.use('/orders', orderRoutes);
router.use('/payments', paymentRoutes);
router.use('/notifications', notificationRoutes);
router.use('/sync', syncRoutes);
router.use('/uploads', uploadRoutes); // Add upload routes

// API info route
router.get('/info', (req, res) => {
    res.json({
        name: process.env.APP_NAME,
        version: process.env.APP_VERSION,
        endpoints: {
            auth: '/api/v1/auth',
            users: '/api/v1/users',
            stores: '/api/v1/stores',
            products: '/api/v1/products',
            cart: '/api/v1/cart',
            orders: '/api/v1/orders',
            payments: '/api/v1/payments',
            notifications: '/api/v1/notifications',
            sync: '/api/v1/sync',
            uploads: '/api/v1/uploads'
        }
    });
});

module.exports = router;