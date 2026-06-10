const express = require('express');
const router = express.Router();
const multer = require('multer');
const path = require('path');
const uploadManager = require('./uploadManager');
const { authenticate, authorize } = require('../middleware/auth');
const { sendResponse } = require('../utils/response');
const { logger } = require('../utils/logger');

// Configure multer for memory storage (we'll handle saving manually)
const storage = multer.diskStorage({
    destination: (req, file, cb) => {
        cb(null, uploadManager.getUploadPath('temp'));
    },
    filename: (req, file, cb) => {
        const ext = path.extname(file.originalname);
        const filename = `${Date.now()}_${Math.random().toString(36).substring(7)}${ext}`;
        cb(null, filename);
    }
});

const upload = multer({
    storage,
    limits: {
        fileSize: parseInt(process.env.MAX_FILE_SIZE) || 5242880
    },
    fileFilter: (req, file, cb) => {
        const allowedTypes = ['image/jpeg', 'image/jpg', 'image/png', 'image/gif', 'image/webp'];
        if (allowedTypes.includes(file.mimetype)) {
            cb(null, true);
        } else {
            cb(new Error('Invalid file type. Only images are allowed.'));
        }
    }
});

// Upload product image (store owner only)
router.post('/products', 
    authenticate,
    authorize('owner', 'admin'),
    upload.single('image'),
    async (req, res, next) => {
        try {
            if (!req.file) {
                return sendResponse(res, 400, null, 'No file uploaded');
            }
            
            const result = await uploadManager.saveFile(
                req.file, 
                'product', 
                req.user.id,
                { generateThumbnails: true, processImage: true }
            );
            
            sendResponse(res, 200, result, 'Image uploaded successfully');
        } catch (error) {
            logger.error('Upload product image error:', error);
            next(error);
        }
    }
);

// Upload multiple product images
router.post('/products/multiple',
    authenticate,
    authorize('owner', 'admin'),
    upload.array('images', 10),
    async (req, res, next) => {
        try {
            if (!req.files || req.files.length === 0) {
                return sendResponse(res, 400, null, 'No files uploaded');
            }
            
            const results = [];
            for (const file of req.files) {
                const result = await uploadManager.saveFile(
                    file, 
                    'product', 
                    req.user.id,
                    { generateThumbnails: true, processImage: true }
                );
                results.push(result);
            }
            
            sendResponse(res, 200, results, `${results.length} images uploaded successfully`);
        } catch (error) {
            logger.error('Upload multiple images error:', error);
            next(error);
        }
    }
);

// Upload receipt image
router.post('/receipts',
    authenticate,
    upload.single('receipt'),
    async (req, res, next) => {
        try {
            if (!req.file) {
                return sendResponse(res, 400, null, 'No file uploaded');
            }
            
            const result = await uploadManager.saveFile(
                req.file, 
                'receipt', 
                req.user.id,
                { generateThumbnails: false, processImage: true }
            );
            
            sendResponse(res, 200, result, 'Receipt uploaded successfully');
        } catch (error) {
            logger.error('Upload receipt error:', error);
            next(error);
        }
    }
);

// Upload avatar
router.post('/avatar',
    authenticate,
    upload.single('avatar'),
    async (req, res, next) => {
        try {
            if (!req.file) {
                return sendResponse(res, 400, null, 'No file uploaded');
            }
            
            // Delete old avatar if exists
            if (req.user.avatar_url) {
                await uploadManager.deleteFile(req.user.avatar_url);
            }
            
            const result = await uploadManager.saveFile(
                req.file, 
                'avatar', 
                req.user.id,
                { 
                    generateThumbnails: false, 
                    processImage: true,
                    width: 400,
                    height: 400,
                    fit: 'cover'
                }
            );
            
            // Update user's avatar URL
            const { query } = require('../config/database');
            await query(
                'UPDATE users SET avatar_url = $1 WHERE id = $2',
                [result.original, req.user.id]
            );
            
            sendResponse(res, 200, result, 'Avatar updated successfully');
        } catch (error) {
            logger.error('Upload avatar error:', error);
            next(error);
        }
    }
);

// Delete uploaded file
router.delete('/:type/:filename',
    authenticate,
    async (req, res, next) => {
        try {
            const { type, filename } = req.params;
            const fileUrl = `/uploads/${type}/${filename}`;
            
            await uploadManager.deleteFile(fileUrl);
            
            sendResponse(res, 200, null, 'File deleted successfully');
        } catch (error) {
            logger.error('Delete file error:', error);
            next(error);
        }
    }
);

// Get file info
router.get('/info',
    authenticate,
    async (req, res, next) => {
        try {
            const { url } = req.query;
            
            if (!url) {
                return sendResponse(res, 400, null, 'URL parameter required');
            }
            
            const info = await uploadManager.getFileInfo(url);
            
            if (!info) {
                return sendResponse(res, 404, null, 'File not found');
            }
            
            sendResponse(res, 200, info, 'File info retrieved');
        } catch (error) {
            logger.error('Get file info error:', error);
            next(error);
        }
    }
);

// Cleanup temp files (admin only)
router.post('/cleanup',
    authenticate,
    authorize('admin'),
    async (req, res, next) => {
        try {
            const { maxAgeHours = 24 } = req.body;
            const deletedCount = await uploadManager.cleanupTempFiles(maxAgeHours);
            
            sendResponse(res, 200, { deleted_count: deletedCount }, 'Temp files cleaned up');
        } catch (error) {
            logger.error('Cleanup error:', error);
            next(error);
        }
    }
);

module.exports = router;