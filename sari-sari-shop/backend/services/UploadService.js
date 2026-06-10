const fs = require('fs').promises;
const path = require('path');
const uploadConfig = require('../config/upload');
const imageProcessor = require('../utils/imageProcessor');
const { logger } = require('../utils/logger');
const { v4: uuidv4 } = require('uuid');

class UploadService {
    async saveFile(file, type, options = {}) {
        try {
            // Validate file
            if (!file) {
                throw new Error('No file provided');
            }
            
            if (!uploadConfig.isValidFileType(file.mimetype)) {
                throw new Error(`Invalid file type. Allowed: ${uploadConfig.ALLOWED_IMAGE_TYPES.join(', ')}`);
            }
            
            if (!uploadConfig.isValidFileSize(file.size)) {
                throw new Error(`File too large. Maximum: ${uploadConfig.getReadableFileSize(uploadConfig.MAX_FILE_SIZE)}`);
            }
            
            // Get upload path
            const uploadPath = path.join(
                uploadConfig.UPLOAD_PATH,
                uploadConfig.getUploadPath(type, options.subPath)
            );
            
            // Ensure directory exists
            await fs.mkdir(uploadPath, { recursive: true });
            
            // Generate filename
            const filename = uploadConfig.generateFilename(file.originalname, options.prefix);
            const filepath = path.join(uploadPath, filename);
            const relativePath = path.relative(uploadConfig.UPLOAD_PATH, filepath);
            
            // Process image
            let processed = false;
            if (file.mimetype.startsWith('image/')) {
                const processResult = await imageProcessor.processImage(file.path, filepath, {
                    width: options.width,
                    height: options.height,
                    quality: options.quality,
                    watermark: options.watermark !== false
                });
                processed = true;
                
                // Optimize if requested
                if (options.optimize) {
                    await imageProcessor.optimizeImage(filepath);
                }
            } else {
                // Move file directly
                await fs.rename(file.path, filepath);
            }
            
            // Generate thumbnails for product images
            let thumbnails = {};
            if (type === 'product' && options.generateThumbnails) {
                thumbnails = await imageProcessor.generateThumbnails(filepath, uploadPath, filename);
            }
            
            // Clean up temp file
            if (file.path !== filepath) {
                try {
                    await fs.unlink(file.path);
                } catch (err) {
                    logger.warn('Failed to delete temp file:', err);
                }
            }
            
            const result = {
                success: true,
                url: `/uploads/${relativePath}`,
                filename,
                size: file.size,
                mimetype: file.mimetype,
                thumbnails,
                processed
            };
            
            logger.info(`File saved: ${result.url}`);
            return result;
        } catch (error) {
            logger.error('Save file error:', error);
            throw error;
        }
    }
    
    async saveMultipleFiles(files, type, options = {}) {
        const results = [];
        const errors = [];
        
        for (const file of files) {
            try {
                const result = await this.saveFile(file, type, options);
                results.push(result);
            } catch (error) {
                errors.push({
                    file: file.originalname,
                    error: error.message
                });
            }
        }
        
        return { results, errors };
    }
    
    async deleteFile(fileUrl) {
        try {
            const relativePath = fileUrl.replace('/uploads/', '');
            const filepath = path.join(uploadConfig.UPLOAD_PATH, relativePath);
            
            // Check if file exists
            try {
                await fs.access(filepath);
            } catch {
                return { success: false, error: 'File not found' };
            }
            
            // Delete file
            await fs.unlink(filepath);
            
            // Delete thumbnails if they exist
            const dir = path.dirname(filepath);
            const filename = path.basename(filepath);
            const ext = path.extname(filename);
            const basename = path.basename(filename, ext);
            
            try {
                const files = await fs.readdir(dir);
                for (const file of files) {
                    if (file.startsWith(basename + '_')) {
                        await fs.unlink(path.join(dir, file));
                    }
                }
            } catch (err) {
                logger.warn('Failed to delete thumbnails:', err);
            }
            
            logger.info(`File deleted: ${fileUrl}`);
            return { success: true };
        } catch (error) {
            logger.error('Delete file error:', error);
            return { success: false, error: error.message };
        }
    }
    
    async getFileInfo(fileUrl) {
        try {
            const relativePath = fileUrl.replace('/uploads/', '');
            const filepath = path.join(uploadConfig.UPLOAD_PATH, relativePath);
            const stats = await fs.stat(filepath);
            
            let imageInfo = null;
            if (filepath.match(/\.(jpg|jpeg|png|gif|webp)$/i)) {
                imageInfo = await imageProcessor.getImageInfo(filepath);
            }
            
            return {
                success: true,
                url: fileUrl,
                size: stats.size,
                sizeHuman: uploadConfig.getReadableFileSize(stats.size),
                created: stats.birthtime,
                modified: stats.mtime,
                imageInfo
            };
        } catch (error) {
            return { success: false, error: 'File not found' };
        }
    }
    
    async cleanupTempFiles(maxAgeHours = 24) {
        const tempDir = path.join(uploadConfig.UPLOAD_PATH, 'temp');
        let deletedCount = 0;
        
        try {
            const deleteRecursive = async (dir) => {
                const items = await fs.readdir(dir);
                const now = Date.now();
                
                for (const item of items) {
                    const itemPath = path.join(dir, item);
                    const stats = await fs.stat(itemPath);
                    
                    if (stats.isDirectory()) {
                        await deleteRecursive(itemPath);
                        try {
                            await fs.rmdir(itemPath);
                        } catch (err) {
                            // Directory not empty
                        }
                    } else {
                        const fileAge = (now - stats.mtimeMs) / (1000 * 60 * 60);
                        if (fileAge > maxAgeHours) {
                            await fs.unlink(itemPath);
                            deletedCount++;
                        }
                    }
                }
            };
            
            await deleteRecursive(tempDir);
            logger.info(`Cleaned up ${deletedCount} temp files`);
            return deletedCount;
        } catch (error) {
            logger.error('Cleanup temp files error:', error);
            return deletedCount;
        }
    }
    
    async getStorageStats() {
        let totalFiles = 0;
        let totalSize = 0;
        let filesByType = {};
        
        const scanDirectory = async (dir, type = 'other') => {
            try {
                const items = await fs.readdir(dir);
                
                for (const item of items) {
                    const itemPath = path.join(dir, item);
                    const stats = await fs.stat(itemPath);
                    
                    if (stats.isDirectory()) {
                        const subType = path.basename(dir);
                        await scanDirectory(itemPath, subType);
                    } else {
                        totalFiles++;
                        totalSize += stats.size;
                        filesByType[type] = (filesByType[type] || 0) + 1;
                    }
                }
            } catch (error) {
                logger.error(`Scan directory error for ${dir}:`, error);
            }
        };
        
        await scanDirectory(uploadConfig.UPLOAD_PATH);
        
        return {
            totalFiles,
            totalSize,
            totalSizeHuman: uploadConfig.getReadableFileSize(totalSize),
            filesByType,
            uploadPath: uploadConfig.UPLOAD_PATH
        };
    }
}

module.exports = new UploadService();