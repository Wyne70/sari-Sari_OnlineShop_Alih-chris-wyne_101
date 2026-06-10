const express = require('express');
const router = express.Router();
const SyncController = require('../controllers/SyncController');
const { authenticate } = require('../middleware/auth');

// All sync routes require authentication
router.use(authenticate);

// Sync endpoint - receive offline changes
router.post('/', SyncController.syncChanges);

// Get pending sync items for device
router.get('/pending', SyncController.getPendingSyncItems);

// Get all changes since timestamp
router.get('/changes', SyncController.getChangesSince);

// Mark sync item as completed
router.patch('/:syncId/complete', SyncController.markSyncComplete);

// Retry failed sync item
router.post('/:syncId/retry', SyncController.retrySync);

// Clear old sync records
router.delete('/cleanup', SyncController.cleanupSyncRecords);

module.exports = router;