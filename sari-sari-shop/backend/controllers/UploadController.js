const uploadService = require('../services/UploadService');
const { sendResponse } = require('../utils/response');
const { logger } = require('../utils/logger');

class UploadController {
    static async uploadSingle(req, res, next) {
        try {
            if (!req.file) {
                return sendResponse(res, 400, null, 'No file uploaded');
            }
            
            const { type } = req.body;
            const options = {
                prefix: req.user?.id,
                generateThumbnails: type === 'product',
                optimize: true,
                watermark: type === 'product'
            };
            
            const result = await uploadService.saveFile(req.file, type, options);
            
            sendResponse(res, 200, result, 'File uploaded successfully');
        } catch (error) {
            logger.error('Upload single error:', error);
            next(error);
        }
    }
    
    static async uploadMultiple(req, res, next) {
        try {
            if (!req.files || req.files.length === 0) {
                return sendResponse(res, 400, null, 'No files uploaded');
            }
            
            const { type } = req.body;
            const options = {
                prefix: req.user?.id,
                generateThumbnails: type === 'product',
                optimize: true
            };
            
            const result = await uploadService.saveMultipleFiles(req.files, type, options);
            
            sendResponse(res, 200, result, `${result.results.length} files uploaded successfully`);
        } catch (error) {
            logger.error('Upload multiple error:', error);
            next(error);
        }
    }
    
    static async deleteFile(req, res, next) {
        try {
            const { fileUrl } = req.body;
            
            if (!fileUrl) {
                return sendResponse(res, 400, null, 'File URL is required');
            }
            
            const result = await uploadService.deleteFile(fileUrl);
            
            if (!result.success) {
                return sendResponse(res, 404, null, result.error);
            }
            
            sendResponse(res, 200, null, 'File deleted successfully');
        } catch (error) {
            logger.error('Delete file error:', error);
            next(error);
        }
    }
    
    static async getFileInfo(req, res, next) {
        try {
            const { url } = req.query;
            
            if (!url) {
                return sendResponse(res, 400, null, 'File URL is required');
            }
            
            const info = await uploadService.getFileInfo(url);
            
            if (!info.success) {
                return sendResponse(res, 404, null, info.error);
            }
            
            sendResponse(res, 200, info, 'File info retrieved');
        } catch (error) {
            logger.error('Get file info error:', error);
            next(error);
        }
    }
    
    static async cleanupTemp(req, res, next) {
        try {
            const { maxAgeHours = 24 } = req.body;
            const deletedCount = await uploadService.cleanupTempFiles(maxAgeHours);
            
            sendResponse(res, 200, { deleted_count: deletedCount }, 'Temp files cleaned up');
        } catch (error) {
            logger.error('Cleanup temp error:', error);
            next(error);
        }
    }
    
    static async getStorageStats(req, res, next) {
        try {
            const stats = await uploadService.getStorageStats();
            
            sendResponse(res, 200, stats, 'Storage statistics retrieved');
        } catch (error) {
            logger.error('Get storage stats error:', error);
            next(error);
        }
    }
}

module.exports = UploadController;