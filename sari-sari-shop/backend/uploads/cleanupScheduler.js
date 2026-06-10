const cron = require('node-cron');
const uploadManager = require('./uploadManager');
const { logger } = require('../utils/logger');

class CleanupScheduler {
    constructor() {
        this.isRunning = false;
    }

    start() {
        if (this.isRunning) {
            logger.warn('Cleanup scheduler is already running');
            return;
        }

        // Run every day at 2 AM
        cron.schedule('0 2 * * *', async () => {
            logger.info('Starting scheduled cleanup job');
            
            try {
                // Clean up temp files older than 24 hours
                const deletedCount = await uploadManager.cleanupTempFiles(24);
                logger.info(`Scheduled cleanup completed: ${deletedCount} files deleted`);
                
                // Clean up orphaned files (files not referenced in database)
                // This would require database integration
                // await this.cleanupOrphanedFiles();
                
            } catch (error) {
                logger.error('Scheduled cleanup error:', error);
            }
        });
        
        this.isRunning = true;
        logger.info('Cleanup scheduler started');
    }

    stop() {
        this.isRunning = false;
        logger.info('Cleanup scheduler stopped');
    }

    async cleanupOrphanedFiles() {
        // This would scan uploads directory and compare with database records
        // Delete files that are not referenced in any product or user record
        logger.info('Orphaned files cleanup would run here');
    }
}

module.exports = new CleanupScheduler();