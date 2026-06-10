const express = require('express');
const router = express.Router();
const ProductController = require('../controllers/ProductController');
const { authenticate, authorize } = require('../middleware/auth');
const { upload } = require('../middleware/upload');
const { USER_ROLES } = require('../config/constants');

// Public routes
router.get('/', ProductController.getAllProducts);
router.get('/search', ProductController.searchProducts);
router.get('/categories', ProductController.getCategories);
router.get('/:id', ProductController.getProductById);

// Protected routes
router.use(authenticate);

// Create product (store owner)
router.post('/', 
    authorize(USER_ROLES.OWNER),
    upload.array('images', 5),
    ProductController.createProduct
);

// Update product
router.put('/:id',
    authorize(USER_ROLES.OWNER),
    upload.array('images', 5),
    ProductController.updateProduct
);

// Delete product
router.delete('/:id',
    authorize(USER_ROLES.OWNER),
    ProductController.deleteProduct
);

// Update product stock
router.patch('/:id/stock',
    authorize(USER_ROLES.OWNER),
    ProductController.updateStock
);

// Get low stock products
router.get('/low-stock/:storeId',
    authorize(USER_ROLES.OWNER),
    ProductController.getLowStock
);

// Upload product image
router.post('/:id/upload-image',
    authorize(USER_ROLES.OWNER),
    upload.single('image'),
    ProductController.uploadProductImage
);

module.exports = router;