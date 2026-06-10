const multer = require('multer');
const path = require('path');
const fs = require('fs');
const uploadConfig = require('../config/upload');
const { logger } = require('../utils/logger');

// Custom storage engine
const storage = multer.diskStorage({
    destination: (req, file, cb) => {
        let uploadPath = path.join(uploadConfig.UPLOAD_PATH, 'temp');
        
        // Determine destination based on file type
        if (req.body.type === 'product' || file.fieldname === 'product_image') {
            uploadPath = path.join(uploadConfig.UPLOAD_PATH, 'temp', 'products');
        } else if (req.body.type === 'receipt' || file.fieldname === 'receipt') {
            uploadPath = path.join(uploadConfig.UPLOAD_PATH, 'temp', 'receipts');
        } else if (req.body.type === 'avatar' || file.fieldname === 'avatar') {
            uploadPath = path.join(uploadConfig.UPLOAD_PATH, 'temp', 'avatars');
        }
        
        // Ensure directory exists
        if (!fs.existsSync(uploadPath)) {
            fs.mkdirSync(uploadPath, { recursive: true });
        }
        
        cb(null, uploadPath);
    },
    filename: (req, file, cb) => {
        const prefix = req.user?.id || 'anonymous';
        const filename = uploadConfig.generateFilename(file.originalname, prefix);
        cb(null, filename);
    }
});

// File filter
const fileFilter = (req, file, cb) => {
    const isValidType = uploadConfig.isValidFileType(file.mimetype);
    const isValidExt = uploadConfig.isValidExtension(file.originalname);
    
    if (isValidType && isValidExt) {
        cb(null, true);
    } else {
        cb(new Error(`Invalid file type. Allowed: ${uploadConfig.ALLOWED_IMAGE_TYPES.join(', ')}`), false);
    }
};

// Create multer instance
const upload = multer({
    storage: storage,
    limits: {
        fileSize: uploadConfig.MAX_FILE_SIZE,
        files: 10 // Max 10 files per request
    },
    fileFilter: fileFilter
});

// Middleware for single file upload
const uploadSingle = (fieldName) => {
    return (req, res, next) => {
        const uploadHandler = upload.single(fieldName);
        
        uploadHandler(req, res, (err) => {
            if (err instanceof multer.MulterError) {
                if (err.code === 'FILE_TOO_LARGE') {
                    return res.status(400).json({
                        success: false,
                        error: `File too large. Maximum size: ${uploadConfig.getReadableFileSize(uploadConfig.MAX_FILE_SIZE)}`
                    });
                }
                return res.status(400).json({
                    success: false,
                    error: err.message
                });
            } else if (err) {
                return res.status(400).json({
                    success: false,
                    error: err.message
                });
            }
            next();
        });
    };
};

// Middleware for multiple files upload
const uploadMultiple = (fieldName, maxCount = 10) => {
    return (req, res, next) => {
        const uploadHandler = upload.array(fieldName, maxCount);
        
        uploadHandler(req, res, (err) => {
            if (err instanceof multer.MulterError) {
                if (err.code === 'FILE_TOO_LARGE') {
                    return res.status(400).json({
                        success: false,
                        error: `File too large. Maximum size: ${uploadConfig.getReadableFileSize(uploadConfig.MAX_FILE_SIZE)}`
                    });
                }
                if (err.code === 'LIMIT_FILE_COUNT') {
                    return res.status(400).json({
                        success: false,
                        error: `Too many files. Maximum: ${maxCount} files`
                    });
                }
                return res.status(400).json({
                    success: false,
                    error: err.message
                });
            } else if (err) {
                return res.status(400).json({
                    success: false,
                    error: err.message
                });
            }
            next();
        });
    };
};

// Middleware for fields upload (different fields)
const uploadFields = (fields) => {
    return (req, res, next) => {
        const uploadHandler = upload.fields(fields);
        
        uploadHandler(req, res, (err) => {
            if (err instanceof multer.MulterError) {
                return res.status(400).json({
                    success: false,
                    error: err.message
                });
            } else if (err) {
                return res.status(400).json({
                    success: false,
                    error: err.message
                });
            }
            next();
        });
    };
};

// Validate uploaded file
const validateUploadedFile = (req, res, next) => {
    if (!req.file && !req.files) {
        return res.status(400).json({
            success: false,
            error: 'No file uploaded'
        });
    }
    next();
};

// Clean temp files middleware
const cleanupTempFiles = async (req, res, next) => {
    const tempDir = path.join(uploadConfig.UPLOAD_PATH, 'temp');
    
    try {
        const files = await fs.promises.readdir(tempDir);
        const now = Date.now();
        const oneHourAgo = now - (60 * 60 * 1000);
        
        for (const file of files) {
            const filePath = path.join(tempDir, file);
            const stats = await fs.promises.stat(filePath);
            
            if (stats.mtimeMs < oneHourAgo) {
                await fs.promises.unlink(filePath);
                logger.info(`Cleaned up temp file: ${file}`);
            }
        }
        next();
    } catch (error) {
        logger.error('Cleanup temp files error:', error);
        next();
    }
};

module.exports = {
    upload,
    uploadSingle,
    uploadMultiple,
    uploadFields,
    validateUploadedFile,
    cleanupTempFiles
};