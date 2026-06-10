const { body, query, param } = require('express-validator');
const uploadConfig = require('../config/upload');

const validateImageUpload = () => {
    return [
        body('type')
            .optional()
            .isIn(['product', 'receipt', 'avatar', 'document'])
            .withMessage('Invalid upload type'),
        
        body('product_id')
            .if(body('type').equals('product'))
            .isUUID()
            .withMessage('Product ID must be a valid UUID'),
        
        body('user_id')
            .if(body('type').equals('avatar'))
            .isUUID()
            .withMessage('User ID must be a valid UUID')
    ];
};

const validateFileDelete = () => {
    return [
        param('filename')
            .notEmpty()
            .withMessage('Filename is required')
            .matches(/^[a-zA-Z0-9_-]+\.(jpg|jpeg|png|gif|webp)$/)
            .withMessage('Invalid filename format'),
        
        param('type')
            .isIn(['products', 'receipts', 'avatars'])
            .withMessage('Invalid file type')
    ];
};

const validateBulkUpload = () => {
    return [
        body('files')
            .isArray()
            .withMessage('Files must be an array')
            .custom(value => value.length <= 10)
            .withMessage('Maximum 10 files per upload'),
        
        body('type')
            .isIn(['product', 'receipt'])
            .withMessage('Invalid upload type'),
        
        body('entity_id')
            .isUUID()
            .withMessage('Entity ID must be a valid UUID')
    ];
};

const validateImageUrl = () => {
    return [
        query('url')
            .notEmpty()
            .withMessage('Image URL is required')
            .isURL()
            .withMessage('Invalid URL format')
            .custom(value => {
                const validExtensions = uploadConfig.ALLOWED_EXTENSIONS;
                const ext = path.extname(value).toLowerCase();
                return validExtensions.includes(ext);
            })
            .withMessage('Invalid image format')
    ];
};

module.exports = {
    validateImageUpload,
    validateFileDelete,
    validateBulkUpload,
    validateImageUrl
};