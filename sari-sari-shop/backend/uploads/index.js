const uploadManager = require('./uploadManager');
const imageProcessor = require('./imageProcessor');
const uploadRoutes = require('./uploadRoutes');
const cleanupScheduler = require('./cleanupScheduler');

// Initialize uploads directory
const initUploads = async () => {
    await uploadManager.ensureDirectoryExists(uploadManager.basePath);
    await uploadManager.ensureDirectoryExists(uploadManager.getUploadPath('temp'));
    await uploadManager.ensureDirectoryExists(uploadManager.getUploadPath('products'));
    await uploadManager.ensureDirectoryExists(uploadManager.getUploadPath('receipts'));
    await uploadManager.ensureDirectoryExists(uploadManager.getUploadPath('avatars'));
    
    // Start cleanup scheduler in production
    if (process.env.NODE_ENV === 'production') {
        cleanupScheduler.start();
    }
};

module.exports = {
    uploadManager,
    imageProcessor,
    uploadRoutes,
    cleanupScheduler,
    initUploads
};