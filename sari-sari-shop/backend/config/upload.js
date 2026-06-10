const path = require('path');
const fs = require('fs');

// Upload Configuration
const uploadConfig = {
    // Paths
    UPLOAD_PATH: process.env.UPLOAD_PATH || './uploads',
    
    // File size limits (5MB default)
    MAX_FILE_SIZE: parseInt(process.env.MAX_FILE_SIZE) || 5242880,
    
    // Allowed image types
    ALLOWED_IMAGE_TYPES: (process.env.ALLOWED_IMAGE_TYPES || 'image/jpeg,image/jpg,image/png,image/gif,image/webp').split(','),
    
    // Watermark settings
    ENABLE_WATERMARK: process.env.ENABLE_WATERMARK === 'true',
    WATERMARK_OPACITY: parseFloat(process.env.WATERMARK_OPACITY) || 0.5,
    
    // Image quality (1-100)
    IMAGE_QUALITY: parseInt(process.env.IMAGE_QUALITY) || 80,
    
    // Thumbnail sizes
    THUMBNAIL_SIZES: {
        small: 100,
        medium: 300,
        large: 600,
        xlarge: 1200
    },
    
    // Image optimization settings
    OPTIMIZATION: {
        progressive: true,
        compressionLevel: 9,
        withoutEnlargement: true
    },
    
    // Allowed file extensions
    ALLOWED_EXTENSIONS: ['.jpg', '.jpeg', '.png', '.gif', '.webp'],
    
    // Maximum width/height for uploaded images
    MAX_DIMENSION: 4000,
    MIN_DIMENSION: 100,
    
    // Image processing options
    PROCESSING_OPTIONS: {
        fit: 'inside',
        position: 'center',
        background: { r: 255, g: 255, b: 255, alpha: 1 }
    },
    
    // Storage directory structure
    getUploadPath: (type, subPath = '') => {
        const date = new Date();
        const year = date.getFullYear();
        const month = String(date.getMonth() + 1).padStart(2, '0');
        
        const paths = {
            product: `products/${year}/${month}`,
            receipt: `receipts/${year}/${month}`,
            avatar: `avatars/${subPath}`,
            temp: 'temp',
            others: `others/${year}/${month}`
        };
        
        return paths[type] || paths.others;
    },
    
    // File naming convention
    generateFilename: (originalname, prefix = '') => {
        const timestamp = Date.now();
        const random = Math.random().toString(36).substring(2, 8);
        const ext = path.extname(originalname);
        const basename = path.basename(originalname, ext);
        const safeBasename = basename.replace(/[^a-zA-Z0-9]/g, '_').substring(0, 50);
        
        if (prefix) {
            return `${prefix}_${timestamp}_${random}${ext}`;
        }
        return `${timestamp}_${random}_${safeBasename}${ext}`;
    },
    
    // Validate file type
    isValidFileType: (mimetype) => {
        return uploadConfig.ALLOWED_IMAGE_TYPES.includes(mimetype);
    },
    
    // Validate file extension
    isValidExtension: (filename) => {
        const ext = path.extname(filename).toLowerCase();
        return uploadConfig.ALLOWED_EXTENSIONS.includes(ext);
    },
    
    // Validate file size
    isValidFileSize: (size) => {
        return size <= uploadConfig.MAX_FILE_SIZE;
    },
    
    // Get file size in human readable format
    getReadableFileSize: (bytes) => {
        if (bytes === 0) return '0 Bytes';
        const k = 1024;
        const sizes = ['Bytes', 'KB', 'MB', 'GB'];
        const i = Math.floor(Math.log(bytes) / Math.log(k));
        return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i];
    },
    
    // Get MIME type from extension
    getMimeType: (filename) => {
        const ext = path.extname(filename).toLowerCase();
        const mimeTypes = {
            '.jpg': 'image/jpeg',
            '.jpeg': 'image/jpeg',
            '.png': 'image/png',
            '.gif': 'image/gif',
            '.webp': 'image/webp'
        };
        return mimeTypes[ext] || 'application/octet-stream';
    }
};

// Create upload directories synchronously on startup
const createUploadDirectories = () => {
    const dirs = [
        uploadConfig.UPLOAD_PATH,
        path.join(uploadConfig.UPLOAD_PATH, 'products'),
        path.join(uploadConfig.UPLOAD_PATH, 'receipts'),
        path.join(uploadConfig.UPLOAD_PATH, 'avatars'),
        path.join(uploadConfig.UPLOAD_PATH, 'temp'),
        path.join(uploadConfig.UPLOAD_PATH, 'others')
    ];
    
    dirs.forEach(dir => {
        if (!fs.existsSync(dir)) {
            fs.mkdirSync(dir, { recursive: true });
            console.log(`Created directory: ${dir}`);
        }
    });
};

// Initialize directories
createUploadDirectories();

module.exports = uploadConfig;