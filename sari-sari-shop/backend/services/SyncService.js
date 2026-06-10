const { query } = require('../config/database');
const { v4: uuidv4 } = require('uuid');
const { SYNC_STATUS, SYNC_OPERATIONS, MAX_RETRY_COUNT } = require('../config/constants');

class SyncService {
    static async addToSyncQueue(entityType, entityId, operation, data, deviceId = null) {
        const syncItem = await query(
            `INSERT INTO sync_queue (id, entity_type, entity_id, operation, data, device_id, status)
             VALUES ($1, $2, $3, $4, $5, $6, 'pending')
             RETURNING *`,
            [uuidv4(), entityType, entityId, operation, data, deviceId]
        );
        
        return syncItem.rows[0];
    }
    
    static async getPendingSyncItems(deviceId = null, limit = 100) {
        let queryText = `SELECT * FROM sync_queue 
                         WHERE status = 'pending' 
                         ORDER BY created_at ASC 
                         LIMIT $1`;
        const params = [limit];
        
        if (deviceId) {
            queryText = `SELECT * FROM sync_queue 
                         WHERE status = 'pending' AND device_id = $1
                         ORDER BY created_at ASC 
                         LIMIT $2`;
            params.unshift(deviceId);
        }
        
        const result = await query(queryText, params);
        return result.rows;
    }
    
    static async markSyncCompleted(syncId) {
        const result = await query(
            `UPDATE sync_queue 
             SET status = 'completed', processed_at = CURRENT_TIMESTAMP
             WHERE id = $1
             RETURNING *`,
            [syncId]
        );
        
        return result.rows[0];
    }
    
    static async markSyncFailed(syncId, error) {
        const result = await query(
            `UPDATE sync_queue 
             SET status = 'failed', 
                 last_error = $1,
                 retry_count = retry_count + 1,
                 processed_at = CURRENT_TIMESTAMP
             WHERE id = $2
             RETURNING *`,
            [error, syncId]
        );
        
        const syncItem = result.rows[0];
        
        // Retry logic
        if (syncItem.retry_count < MAX_RETRY_COUNT) {
            await this.retrySync(syncId);
        }
        
        return syncItem;
    }
    
    static async retrySync(syncId) {
        const result = await query(
            `UPDATE sync_queue 
             SET status = 'pending', 
                 last_error = NULL,
                 processed_at = NULL
             WHERE id = $1 AND retry_count < $2
             RETURNING *`,
            [syncId, MAX_RETRY_COUNT]
        );
        
        return result.rows[0];
    }
    
    static async processSyncItem(syncItem) {
        try {
            let result;
            
            switch (syncItem.operation) {
                case SYNC_OPERATIONS.CREATE:
                    result = await this.processCreateSync(syncItem);
                    break;
                case SYNC_OPERATIONS.UPDATE:
                    result = await this.processUpdateSync(syncItem);
                    break;
                case SYNC_OPERATIONS.DELETE:
                    result = await this.processDeleteSync(syncItem);
                    break;
                default:
                    throw new Error(`Unknown operation: ${syncItem.operation}`);
            }
            
            await this.markSyncCompleted(syncItem.id);
            return result;
        } catch (error) {
            await this.markSyncFailed(syncItem.id, error.message);
            throw error;
        }
    }
    
    static async processCreateSync(syncItem) {
        const { entity_type, data } = syncItem;
        
        switch (entity_type) {
            case 'product':
                // Check if product already exists
                const existingProduct = await query(
                    'SELECT id FROM products WHERE id = $1',
                    [data.id]
                );
                
                if (existingProduct.rows.length === 0) {
                    await query(
                        `INSERT INTO products (id, store_id, name, slug, description, category, 
                                               price, original_price, quantity, unit, images, thumbnail_url)
                         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)`,
                        [data.id, data.store_id, data.name, data.slug, data.description,
                         data.category, data.price, data.original_price, data.quantity,
                         data.unit, data.images, data.thumbnail_url]
                    );
                }
                break;
                
            case 'order':
                await query(
                    `INSERT INTO orders (id, order_number, user_id, store_id, subtotal, 
                                        shipping_fee, tax, discount, total_amount, status, 
                                        payment_status, notes, shipping_address)
                     VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13)`,
                    [data.id, data.order_number, data.user_id, data.store_id, data.subtotal,
                     data.shipping_fee, data.tax, data.discount, data.total_amount,
                     data.status, data.payment_status, data.notes, data.shipping_address]
                );
                break;
                
            default:
                throw new Error(`Unsupported entity type: ${entity_type}`);
        }
        
        return true;
    }
    
    static async processUpdateSync(syncItem) {
        const { entity_type, entity_id, data } = syncItem;
        
        // Use timestamp-based conflict resolution
        const result = await query(
            `SELECT updated_at FROM ${entity_type}s WHERE id = $1`,
            [entity_id]
        );
        
        if (result.rows.length > 0) {
            const serverUpdatedAt = new Date(result.rows[0].updated_at);
            const clientUpdatedAt = new Date(data.updated_at);
            
            // Server version is newer, skip update
            if (serverUpdatedAt > clientUpdatedAt) {
                return { resolved: false, conflict: true, server_version: result.rows[0] };
            }
        }
        
        // Proceed with update
        const setClause = Object.keys(data)
            .filter(key => key !== 'id' && key !== 'created_at')
            .map((key, index) => `${key} = $${index + 2}`)
            .join(', ');
        
        const values = [entity_id, ...Object.values(data).filter(val => val !== undefined)];
        
        await query(
            `UPDATE ${entity_type}s SET ${setClause}, updated_at = CURRENT_TIMESTAMP
             WHERE id = $1`,
            values
        );
        
        return { resolved: true, conflict: false };
    }
    
    static async processDeleteSync(syncItem) {
        const { entity_type, entity_id } = syncItem;
        
        await query(
            `DELETE FROM ${entity_type}s WHERE id = $1`,
            [entity_id]
        );
        
        return true;
    }
    
    static async getChangesSince(userId, lastSync, entityTypes = null) {
        const changes = {};
        const types = entityTypes || ['product', 'order', 'store', 'user'];
        
        for (const type of types) {
            const result = await query(
                `SELECT * FROM ${type}s 
                 WHERE updated_at > $1 
                 AND (user_id = $2 OR store_id IN (SELECT id FROM stores WHERE owner_id = $2))
                 ORDER BY updated_at ASC`,
                [lastSync, userId]
            );
            
            changes[type] = result.rows;
        }
        
        return changes;
    }
    
    static async cleanupSyncRecords(daysOld = 7) {
        const result = await query(
            `DELETE FROM sync_queue 
             WHERE status IN ('completed', 'failed') 
             AND created_at < NOW() - INTERVAL '${daysOld} days'
             RETURNING id`,
            []
        );
        
        return result.rowCount;
    }
    
    static async getSyncStats(deviceId = null) {
        let queryText = `SELECT 
                            status,
                            COUNT(*) as count
                         FROM sync_queue`;
        const params = [];
        
        if (deviceId) {
            queryText += ` WHERE device_id = $1`;
            params.push(deviceId);
        }
        
        queryText += ` GROUP BY status`;
        
        const result = await query(queryText, params);
        
        const stats = {
            pending: 0,
            processing: 0,
            completed: 0,
            failed: 0
        };
        
        result.rows.forEach(row => {
            stats[row.status] = parseInt(row.count);
        });
        
        return stats;
    }
    
    static async batchProcessSync(syncItems) {
        const results = [];
        
        for (const item of syncItems) {
            try {
                const result = await this.processSyncItem(item);
                results.push({ id: item.id, success: true, result });
            } catch (error) {
                results.push({ id: item.id, success: false, error: error.message });
            }
        }
        
        return results;
    }
}

module.exports = SyncService;