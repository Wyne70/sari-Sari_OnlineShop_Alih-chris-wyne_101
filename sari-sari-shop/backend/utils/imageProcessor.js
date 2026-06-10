const sharp = require('sharp');
const fs = require('fs').promises;
const path = require('path');
const uploadConfig = require('../config/upload');
const { logger } = require('./logger');

class ImageProcessorUtil {
    constructor() {
        this.config = uploadConfig;
    }

    async processImage(inputPath, outputPath, options = {}) {
        try {
            let pipeline = sharp(inputPath);
            
            // Get metadata
            const metadata = await pipeline.metadata();
            
            // Validate dimensions
            if (metadata.width > this.config.MAX_DIMENSION || 
                metadata.height > this.config.MAX_DIMENSION) {
                pipeline = pipeline.resize(this.config.MAX_DIMENSION, this.config.MAX_DIMENSION, {
                    fit: this.config.PROCESSING_OPTIONS.fit,
                    withoutEnlargement: this.config.OPTIMIZATION.withoutEnlargement
                });
            }
            
            // Apply resize if specified
            if (options.width || options.height) {
                pipeline = pipeline.resize(options.width, options.height, {
                    fit: options.fit || this.config.PROCESSING_OPTIONS.fit,
                    position: options.position || this.config.PROCESSING_OPTIONS.position,
                    background: options.background || this.config.PROCESSING_OPTIONS.background
                });
            }
            
            // Apply quality optimization
            const quality = options.quality || this.config.IMAGE_QUALITY;
            
            // Format-specific optimization
            if (outputPath.endsWith('.jpg') || outputPath.endsWith('.jpeg')) {
                pipeline = pipeline.jpeg({ 
                    quality, 
                    progressive: this.config.OPTIMIZATION.progressive 
                });
            } else if (outputPath.endsWith('.png')) {
                pipeline = pipeline.png({ 
                    quality, 
                    compressionLevel: this.config.OPTIMIZATION.compressionLevel 
                });
            } else if (outputPath.endsWith('.webp')) {
                pipeline = pipeline.webp({ quality });
            }
            
            // Apply watermark if enabled
            if (this.config.ENABLE_WATERMARK && options.watermark !== false) {
                pipeline = await this.applyWatermark(pipeline);
            }
            
            await pipeline.toFile(outputPath);
            
            return {
                success: true,
                originalSize: (await fs.stat(inputPath)).size,
                processedSize: (await fs.stat(outputPath)).size,
                metadata
            };
        } catch (error) {
            logger.error('Image processing error:', error);
            throw error;
        }
    }

    async applyWatermark(pipeline) {
        try {
            const watermarkPath = path.join(__dirname, '../uploads/watermark.png');
            
            try {
                await fs.access(watermarkPath);
                return pipeline.composite([{
                    input: watermarkPath,
                    gravity: 'southeast',
                    opacity: this.config.WATERMARK_OPACITY
                }]);
            } catch {
                logger.warn('Watermark file not found');
                return pipeline;
            }
        } catch (error) {
            logger.error('Apply watermark error:', error);
            return pipeline;
        }
    }

    async generateThumbnails(imagePath, outputDir, filename) {
        const thumbnails = {};
        const ext = path.extname(filename);
        const basename = path.basename(filename, ext);
        
        for (const [size, dimension] of Object.entries(this.config.THUMBNAIL_SIZES)) {
            const thumbnailName = `${basename}_${size}${ext}`;
            const thumbnailPath = path.join(outputDir, thumbnailName);
            
            await sharp(imagePath)
                .resize(dimension, dimension, {
                    fit: 'cover',
                    position: 'center'
                })
                .toFile(thumbnailPath);
            
            thumbnails[size] = `/uploads/${path.relative(this.config.UPLOAD_PATH, thumbnailPath)}`;
        }
        
        return thumbnails;
    }

    async optimizeImage(imagePath, options = {}) {
        try {
            const stats = await fs.stat(imagePath);
            const originalSize = stats.size;
            
            const tempPath = imagePath + '.tmp';
            const result = await this.processImage(imagePath, tempPath, options);
            
            if (result.processedSize < originalSize) {
                await fs.rename(tempPath, imagePath);
                const savings = ((originalSize - result.processedSize) / originalSize * 100).toFixed(2);
                logger.info(`Image optimized: ${path.basename(imagePath)} (${(originalSize/1024).toFixed(2)}KB -> ${(result.processedSize/1024).toFixed(2)}KB, ${savings}% saved)`);
                return true;
            } else {
                await fs.unlink(tempPath);
                logger.info(`Skipped optimization: ${path.basename(imagePath)} (no size improvement)`);
                return false;
            }
        } catch (error) {
            logger.error('Optimize image error:', error);
            return false;
        }
    }

    async getImageInfo(imagePath) {
        try {
            const metadata = await sharp(imagePath).metadata();
            const stats = await fs.stat(imagePath);
            
            return {
                width: metadata.width,
                height: metadata.height,
                format: metadata.format,
                size: stats.size,
                sizeKB: (stats.size / 1024).toFixed(2),
                sizeMB: (stats.size / 1024 / 1024).toFixed(2),
                aspectRatio: (metadata.width / metadata.height).toFixed(2),
                channels: metadata.channels,
                space: metadata.space,
                hasAlpha: metadata.hasAlpha || false
            };
        } catch (error) {
            logger.error('Get image info error:', error);
            return null;
        }
    }

    async isImageValid(imagePath) {
        try {
            const metadata = await sharp(imagePath).metadata();
            
            // Check minimum dimensions
            if (metadata.width < this.config.MIN_DIMENSION || 
                metadata.height < this.config.MIN_DIMENSION) {
                return { valid: false, reason: `Image too small. Minimum: ${this.config.MIN_DIMENSION}px` };
            }
            
            // Check maximum dimensions
            if (metadata.width > this.config.MAX_DIMENSION || 
                metadata.height > this.config.MAX_DIMENSION) {
                return { valid: false, reason: `Image too large. Maximum: ${this.config.MAX_DIMENSION}px` };
            }
            
            return { valid: true };
        } catch (error) {
            return { valid: false, reason: 'Invalid or corrupt image file' };
        }
    }

    async compressImage(imagePath, targetSizeKB = 100) {
        try {
            let quality = 80;
            let result = await this.processImage(imagePath, imagePath + '.compressed', { quality });
            
            while (result.processedSize / 1024 > targetSizeKB && quality > 20) {
                quality -= 10;
                result = await this.processImage(imagePath, imagePath + '.compressed', { quality });
            }
            
            if (result.processedSize / 1024 <= targetSizeKB) {
                await fs.rename(imagePath + '.compressed', imagePath);
                return { success: true, finalSize: result.processedSize, quality };
            } else {
                await fs.unlink(imagePath + '.compressed');
                return { success: false, reason: 'Cannot compress to target size' };
            }
        } catch (error) {
            logger.error('Compress image error:', error);
            return { success: false, error: error.message };
        }
    }
}

module.exports = new ImageProcessorUtil();