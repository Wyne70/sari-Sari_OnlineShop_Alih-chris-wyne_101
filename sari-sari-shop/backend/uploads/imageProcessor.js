const sharp = require('sharp');
const fs = require('fs').promises;
const path = require('path');
const { logger } = require('../utils/logger');

class ImageProcessor {
    constructor() {
        this.watermarkPath = path.join(__dirname, 'watermark.png');
    }

    async resize(imagePath, width, height, options = {}) {
        try {
            let pipeline = sharp(imagePath);
            
            if (width && height) {
                pipeline = pipeline.resize(width, height, {
                    fit: options.fit || 'cover',
                    position: options.position || 'center',
                    withoutEnlargement: options.withoutEnlargement || true
                });
            } else if (width) {
                pipeline = pipeline.resize(width, null, {
                    withoutEnlargement: options.withoutEnlargement || true
                });
            } else if (height) {
                pipeline = pipeline.resize(null, height, {
                    withoutEnlargement: options.withoutEnlargement || true
                });
            }
            
            const outputPath = imagePath.replace(/(\.[^/.]+)$/, `_resized${options.suffix || ''}$1`);
            await pipeline.toFile(outputPath);
            
            return outputPath;
        } catch (error) {
            logger.error('Image resize error:', error);
            throw error;
        }
    }

    async addWatermark(imagePath, watermarkPath = null, options = {}) {
        try {
            const watermark = watermarkPath || this.watermarkPath;
            
            // Check if watermark exists
            try {
                await fs.access(watermark);
            } catch {
                logger.warn('Watermark file not found, skipping watermark');
                return imagePath;
            }
            
            const outputPath = imagePath.replace(/(\.[^/.]+)$/, `_watermarked$1`);
            
            await sharp(imagePath)
                .composite([
                    {
                        input: watermark,
                        gravity: options.gravity || 'southeast',
                        opacity: options.opacity || 0.5,
                        tile: options.tile || false
                    }
                ])
                .toFile(outputPath);
            
            return outputPath;
        } catch (error) {
            logger.error('Add watermark error:', error);
            return imagePath;
        }
    }

    async optimize(imagePath, options = {}) {
        try {
            const metadata = await sharp(imagePath).metadata();
            const outputPath = imagePath.replace(/(\.[^/.]+)$/, `_optimized$1`);
            
            let pipeline = sharp(imagePath);
            
            // Optimize based on format
            if (metadata.format === 'jpeg' || metadata.format === 'jpg') {
                pipeline = pipeline.jpeg({
                    quality: options.quality || 80,
                    progressive: true,
                    mozjpeg: true
                });
            } else if (metadata.format === 'png') {
                pipeline = pipeline.png({
                    quality: options.quality || 80,
                    compressionLevel: 9,
                    palette: true
                });
            } else if (metadata.format === 'webp') {
                pipeline = pipeline.webp({
                    quality: options.quality || 80
                });
            }
            
            await pipeline.toFile(outputPath);
            
            // Compare file sizes
            const originalSize = (await fs.stat(imagePath)).size;
            const optimizedSize = (await fs.stat(outputPath)).size;
            
            if (optimizedSize < originalSize) {
                await fs.rename(outputPath, imagePath);
                logger.info(`Optimized image: ${path.basename(imagePath)} (${originalSize} -> ${optimizedSize} bytes)`);
            } else {
                await fs.unlink(outputPath);
                logger.info(`Skipped optimization for ${path.basename(imagePath)} (no size improvement)`);
            }
            
            return true;
        } catch (error) {
            logger.error('Image optimize error:', error);
            return false;
        }
    }

    async createProductGallery(productId, imagePaths) {
        try {
            const gallery = [];
            
            for (let i = 0; i < imagePaths.length; i++) {
                const imagePath = imagePaths[i];
                const sizes = {
                    original: `/uploads/products/${productId}/original_${i}.jpg`,
                    large: `/uploads/products/${productId}/large_${i}.jpg`,
                    medium: `/uploads/products/${productId}/medium_${i}.jpg`,
                    small: `/uploads/products/${productId}/small_${i}.jpg`,
                    thumbnail: `/uploads/products/${productId}/thumb_${i}.jpg`
                };
                
                // Generate different sizes
                await sharp(imagePath)
                    .resize(1200, 1200, { fit: 'inside', withoutEnlargement: true })
                    .jpeg({ quality: 85 })
                    .toFile(path.join(process.env.UPLOAD_PATH || 'uploads', sizes.original));
                
                await sharp(imagePath)
                    .resize(800, 800, { fit: 'inside', withoutEnlargement: true })
                    .jpeg({ quality: 80 })
                    .toFile(path.join(process.env.UPLOAD_PATH || 'uploads', sizes.large));
                
                await sharp(imagePath)
                    .resize(400, 400, { fit: 'cover' })
                    .jpeg({ quality: 75 })
                    .toFile(path.join(process.env.UPLOAD_PATH || 'uploads', sizes.medium));
                
                await sharp(imagePath)
                    .resize(200, 200, { fit: 'cover' })
                    .jpeg({ quality: 70 })
                    .toFile(path.join(process.env.UPLOAD_PATH || 'uploads', sizes.small));
                
                await sharp(imagePath)
                    .resize(100, 100, { fit: 'cover' })
                    .jpeg({ quality: 60 })
                    .toFile(path.join(process.env.UPLOAD_PATH || 'uploads', sizes.thumbnail));
                
                gallery.push(sizes);
            }
            
            return gallery;
        } catch (error) {
            logger.error('Create product gallery error:', error);
            throw error;
        }
    }

    async getImageMetadata(imagePath) {
        try {
            const metadata = await sharp(imagePath).metadata();
            return {
                width: metadata.width,
                height: metadata.height,
                format: metadata.format,
                size: (await fs.stat(imagePath)).size,
                space: metadata.space,
                channels: metadata.channels,
                density: metadata.density
            };
        } catch (error) {
            logger.error('Get image metadata error:', error);
            return null;
        }
    }

    async convertFormat(imagePath, targetFormat, options = {}) {
        try {
            const ext = path.extname(imagePath);
            const outputPath = imagePath.replace(ext, `.${targetFormat}`);
            
            let pipeline = sharp(imagePath);
            
            switch (targetFormat) {
                case 'jpg':
                case 'jpeg':
                    pipeline = pipeline.jpeg({
                        quality: options.quality || 80,
                        progressive: true
                    });
                    break;
                case 'png':
                    pipeline = pipeline.png({
                        quality: options.quality || 80,
                        compressionLevel: 9
                    });
                    break;
                case 'webp':
                    pipeline = pipeline.webp({
                        quality: options.quality || 80
                    });
                    break;
                default:
                    throw new Error(`Unsupported format: ${targetFormat}`);
            }
            
            await pipeline.toFile(outputPath);
            return outputPath;
        } catch (error) {
            logger.error('Convert format error:', error);
            throw error;
        }
    }

    async createBlurHash(imagePath) {
        // This would integrate with a blurhash library
        // For now, return a placeholder
        return 'LEHV6nWB2yk8pyo0adR*.7kCMdnj';
    }
}

module.exports = new ImageProcessor();