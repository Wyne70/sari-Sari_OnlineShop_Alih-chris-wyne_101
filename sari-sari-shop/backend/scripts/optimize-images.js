#!/usr/bin/env node

const fs = require('fs').promises;
const path = require('path');
const sharp = require('sharp');
const uploadConfig = require('../config/upload');
const { logger } = require('../utils/logger');

async function optimizeImages() {
    console.log('🖼️  Starting image optimization...\n');
    
    const uploadPath = uploadConfig.UPLOAD_PATH;
    let optimizedCount = 0;
    let totalSavedBytes = 0;
    
    async function processDirectory(dir) {
        try {
            const items = await fs.readdir(dir);
            
            for (const item of items) {
                const itemPath = path.join(dir, item);
                const stats = await fs.stat(itemPath);
                
                if (stats.isDirectory()) {
                    // Skip temp directory
                    if (item !== 'temp') {
                        await processDirectory(itemPath);
                    }
                } else if (item.match(/\.(jpg|jpeg|png|gif|webp)$/i)) {
                    const originalSize = stats.size;
                    const tempPath = itemPath + '.tmp';
                    
                    try {
                        // Optimize image
                        let pipeline = sharp(itemPath);
                        const metadata = await pipeline.metadata();
                        
                        if (metadata.format === 'jpeg' || metadata.format === 'jpg') {
                            pipeline = pipeline.jpeg({ quality: 80, progressive: true });
                        } else if (metadata.format === 'png') {
                            pipeline = pipeline.png({ quality: 80, compressionLevel: 9 });
                        } else if (metadata.format === 'webp') {
                            pipeline = pipeline.webp({ quality: 80 });
                        }
                        
                        await pipeline.toFile(tempPath);
                        
                        const newSize = (await fs.stat(tempPath)).size;
                        
                        if (newSize < originalSize) {
                            await fs.rename(tempPath, itemPath);
                            const saved = originalSize - newSize;
                            totalSavedBytes += saved;
                            optimizedCount++;
                            
                            console.log(`✅ Optimized: ${path.basename(itemPath)} (${(originalSize/1024).toFixed(2)}KB -> ${(newSize/1024).toFixed(2)}KB, saved ${(saved/1024).toFixed(2)}KB)`);
                        } else {
                            await fs.unlink(tempPath);
                            console.log(`⏭️  Skipped: ${path.basename(itemPath)} (no size improvement)`);
                        }
                    } catch (error) {
                        console.log(`❌ Failed: ${path.basename(itemPath)} - ${error.message}`);
                    }
                }
            }
        } catch (error) {
            console.error(`Error processing directory ${dir}:`, error.message);
        }
    }
    
    try {
        await processDirectory(uploadPath);
        
        console.log('\n' + '='.repeat(50));
        console.log(`📊 Optimization Summary:`);
        console.log(`   Files optimized: ${optimizedCount}`);
        console.log(`   Total saved: ${(totalSavedBytes/1024/1024).toFixed(2)}MB`);
        console.log('='.repeat(50));
        
        process.exit(0);
    } catch (error) {
        console.error('❌ Optimization failed:', error.message);
        process.exit(1);
    }
}

// Run if called directly
if (require.main === module) {
    optimizeImages();
}

module.exports = optimizeImages;