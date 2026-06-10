const express = require('express');
const router = express.Router();
const UploadController = require('../controllers/UploadController');
const { authenticate, authorize } = require('../middleware/auth');
const { uploadSingle, uploadMultiple } = require('../middleware/uploadMiddleware');
const { validateImageUpload, validateFileDelete } = require('../middleware/uploadValidator');

// Protected routes (require authentication)
router.use(authenticate);

// Upload single file
router.post(
    '/single',
    uploadSingle('file'),
    validateImageUpload(),
    UploadController.uploadSingle
);

// Upload multiple files
router.post(
    '/multiple',
    uploadMultiple('files', 10),
    validateImageUpload(),
    UploadController.uploadMultiple
);

// Upload product image (with additional validation)
router.post(
    '/product',
    authorize('owner', 'admin'),
    uploadSingle('image'),
    UploadController.uploadSingle
);

// Upload product images (multiple)
router.post(
    '/products',
    authorize('owner', 'admin'),
    uploadMultiple('images', 5),
    UploadController.uploadMultiple
);

// Upload receipt
router.post(
    '/receipt',
    uploadSingle('receipt'),
    UploadController.uploadSingle
);

// Upload avatar
router.post(
    '/avatar',
    uploadSingle('avatar'),
    UploadController.uploadSingle
);

// Delete file
router.delete(
    '/file',
    validateFileDelete(),
    UploadController.deleteFile
);

// Get file info
router.get(
    '/info',
    UploadController.getFileInfo
);

// Cleanup temp files (admin only)
router.post(
    '/cleanup',
    authorize('admin'),
    UploadController.cleanupTemp
);

// Get storage stats (admin only)
router.get(
    '/stats',
    authorize('admin'),
    UploadController.getStorageStats
);

module.exports = router;