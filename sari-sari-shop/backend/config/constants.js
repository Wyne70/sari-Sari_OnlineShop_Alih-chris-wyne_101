module.exports = {
    USER_ROLES: {
        BUYER: 'buyer',
        OWNER: 'owner',
        ADMIN: 'admin'
    },
    
    ORDER_STATUS: {
        PENDING: 'pending',
        PROCESSING: 'processing',
        CONFIRMED: 'confirmed',
        SHIPPED: 'shipped',
        DELIVERED: 'delivered',
        CANCELLED: 'cancelled',
        REFUNDED: 'refunded',
        DISPUTED: 'disputed'
    },
    
    PAYMENT_STATUS: {
        UNPAID: 'unpaid',
        PAID: 'paid',
        REFUNDED: 'refunded',
        FAILED: 'failed',
        PENDING: 'pending'
    },
    
    PAYMENT_METHODS: {
        CASH: 'cash',
        GCASH: 'gcash',
        PAYMAYA: 'paymaya',
        BANK_TRANSFER: 'bank_transfer',
        CREDIT_CARD: 'credit_card'
    },
    
    SYNC_OPERATIONS: {
        CREATE: 'CREATE',
        UPDATE: 'UPDATE',
        DELETE: 'DELETE'
    },
    
    SYNC_STATUS: {
        PENDING: 'pending',
        PROCESSING: 'processing',
        COMPLETED: 'completed',
        FAILED: 'failed'
    },
    
    MAX_RETRY_COUNT: 3,
    BATCH_SIZE: 100
};