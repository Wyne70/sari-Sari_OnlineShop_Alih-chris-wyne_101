const fs = require('fs').promises;
const path = require('path');
const sharp = require('sharp');
const { v4: uuidv4 } = require('uuid');
const { logger } = require('../utils/logger');

class UploadManager {
    constructor() {
        this.basePath = process.env.UPLOAD_PATH || path.join(__dirname);
        this.allowedTypes = ['image/jpeg', 'image/jpg', 'image/png', 'image/gif', 'image/webp'];
        this.maxSize = parseInt(process.env.MAX_FILE_SIZE) || 5242880; // 5MB
        this.thumbnailSizes = {
            small: 100,
            medium: 300,
            large: 600
        };
    }

    async ensureDirectoryExists(dirPath) {
        try {
            await fs.access(dirPath);
        } catch {
            await fs.mkdir(dirPath, { recursive: true });
        }
    }

    getUploadPath(type, subPath = '') {
        const date = new Date();
        const year = date.getFullYear();
        const month = String(date.getMonth() + 1).padStart(2, '0');
        
        let uploadDir;
        switch (type) {
            case 'product':
                uploadDir = path.join(this.basePath, 'products', String(year), month);
                break;
            case 'receipt':
                uploadDir = path.join(this.basePath, 'receipts', String(year), month);
                break;
            case 'avatar':
                uploadDir = path.join(this.basePath, 'avatars', subPath);
                break;
            case 'temp':
                uploadDir = path.join(this.basePath, 'temp');
                break;
            default:
                uploadDir = path.join(this.basePath, 'others', String(year), month);
        }
        
        return uploadDir;
    }

    async saveFile(file, type, identifier = null, options = {}) {
        try {
            // Validate file
            if (!this.allowedTypes.includes(file.mimetype)) {
                throw new Error(`File type ${file.mimetype} is not allowed`);
            }
            
            if (file.size > this.maxSize) {
                throw new Error(`File size ${file.size} exceeds limit ${this.maxSize}`);
            }
            
            // Get upload path
            let uploadPath = this.getUploadPath(type, identifier);
            await this.ensureDirectoryExists(uploadPath);
            
            // Generate filename
            const ext = path.extname(file.originalname);
            const filename = `${uuidv4()}${ext}`;
            const filepath = path.join(uploadPath, filename);
            const relativePath = path.relative(this.basePath, filepath);
            
            // Process image if needed
            let processed = false;
            if (options.processImage !== false && file.mimetype.startsWith('image/')) {
                await this.processImage(file.path, filepath, options);
                processed = true;
            } else {
                // Move file directly
                await fs.rename(file.path, filepath);
            }
            
            // Generate thumbnails for product images
            let thumbnails = {};
            if (type === 'product' && options.generateThumbnails !== false) {
                thumbnails = await this.generateThumbnails(filepath, uploadPath, filename);
            }
            
            // Clean up temp file if it exists
            if (!processed && file.path !== filepath) {
                try {
                    await fs.unlink(file.path);
                } catch (err) {
                    logger.warn('Failed to delete temp file:', err);
                }
            }
            
            return {
                original: `/uploads/${relativePath}`,
                filename,
                size: file.size,
                mimetype: file.mimetype,
                thumbnails,
                path: filepath
            };
        } catch (error) {
            logger.error('Save file error:', error);
            throw error;
        }
    }

    async processImage(inputPath, outputPath, options = {}) {
        try {
            let pipeline = sharp(inputPath);
            
            // Resize if dimensions provided
            if (options.width || options.height) {
                pipeline = pipeline.resize(options.width, options.height, {
                    fit: options.fit || 'inside',
                    withoutEnlargement: true
                });
            }
            
            // Optimize quality
            if (outputPath.endsWith('.jpg') || outputPath.endsWith('.jpeg')) {
                pipeline = pipeline.jpeg({ quality: options.quality || 80, progressive: true });
            } else if (outputPath.endsWith('.png')) {
                pipeline = pipeline.png({ quality: options.quality || 80, compressionLevel: 9 });
            } else if (outputPath.endsWith('.webp')) {
                pipeline = pipeline.webp({ quality: options.quality || 80 });
            }
            
            await pipeline.toFile(outputPath);
            return true;
        } catch (error) {
            logger.error('Image processing error:', error);
            throw error;
        }
    }

    async generateThumbnails(filepath, uploadPath, filename) {
        const thumbnails = {};
        const ext = path.extname(filename);
        const basename = path.basename(filename, ext);
        
        for (const [size, dimension] of Object.entries(this.thumbnailSizes)) {
            const thumbnailName = `${basename}_${size}${ext}`;
            const thumbnailPath = path.join(uploadPath, thumbnailName);
            
            await sharp(filepath)
                .resize(dimension, dimension, {
                    fit: 'cover',
                    position: 'center'
                })
                .toFile(thumbnailPath);
            
            thumbnails[size] = `/uploads/${path.relative(this.basePath, thumbnailPath)}`;
        }
        
        return thumbnails;
    }

    async deleteFile(fileUrl) {
        try {
            // Convert URL to file path
            const relativePath = fileUrl.replace('/uploads/', '');
            const filepath = path.join(this.basePath, relativePath);
            
            // Delete main file
            await fs.unlink(filepath);
            
            // Delete thumbnails if they exist
            const dir = path.dirname(filepath);
            const filename = path.basename(filepath);
            const ext = path.extname(filename);
            const basename = path.basename(filename, ext);
            
            const files = await fs.readdir(dir);
            for (const file of files) {
                if (file.startsWith(basename + '_')) {
                    await fs.unlink(path.join(dir, file));
                }
            }
            
            return true;
        } catch (error) {
            logger.error('Delete file error:', error);
            return false;
        }
    }

    async deleteDirectory(dirPath) {
        try {
            await fs.rm(dirPath, { recursive: true, force: true });
            return true;
        } catch (error) {
            logger.error('Delete directory error:', error);
            return false;
        }
    }

    async cleanupTempFiles(maxAgeHours = 24) {
        try {
            const tempDir = this.getUploadPath('temp');
            const files = await fs.readdir(tempDir);
            const now = Date.now();
            let deletedCount = 0;
            
            for (const file of files) {
                const filepath = path.join(tempDir, file);
                const stats = await fs.stat(filepath);
                const fileAge = (now - stats.mtimeMs) / (1000 * 60 * 60); // hours
                
                if (fileAge > maxAgeHours) {
                    await fs.unlink(filepath);
                    deletedCount++;
                }
            }
            
            logger.info(`Cleaned up ${deletedCount} temp files`);
            return deletedCount;
        } catch (error) {
            logger.error('Cleanup temp files error:', error);
            return 0;
        }
    }

    async getFileInfo(fileUrl) {
        try {
            const relativePath = fileUrl.replace('/uploads/', '');
            const filepath = path.join(this.basePath, relativePath);
            const stats = await fs.stat(filepath);
            
            return {
                url: fileUrl,
                size: stats.size,
                created: stats.birthtime,
                modified: stats.mtime
            };
        } catch (error) {
            return null;
        }
    }

    async validateAndOptimizeImage(filePath, options = {}) {
        try {
            const metadata = await sharp(filePath).metadata();
            
            // Check if image is too large
            if (metadata.width > 2000 || metadata.height > 2000) {
                const optimizedPath = filePath.replace(/(\.[^/.]+)$/, '_optimized$1');
                await sharp(filePath)
                    .resize(2000, 2000, { fit: 'inside', withoutEnlargement: true })
                    .toFile(optimizedPath);
                
                await fs.rename(optimizedPath, filePath);
                logger.info(`Optimized image: ${path.basename(filePath)}`);
            }
            
            return metadata;
        } catch (error) {
            logger.error('Image validation error:', error);
            throw error;
        }
    }
}

module.exports = new UploadManager();