const Notification = require('../models/Notification');
const { v4: uuidv4 } = require('uuid');

class NotificationService {
    static async createNotification(userId, type, title, message, data = null) {
        const notification = await Notification.create({
            id: uuidv4(),
            user_id: userId,
            type,
            title,
            message,
            data
        });
        
        return notification;
    }
    
    static async getUserNotifications(userId, filters, pagination) {
        const notifications = await Notification.findByUser(userId, filters, pagination);
        const unreadCount = await Notification.getUnreadCount(userId);
        
        return {
            notifications,
            unread_count: unreadCount
        };
    }
    
    static async markAsRead(notificationId, userId) {
        const notification = await Notification.markAsRead(notificationId, userId);
        
        if (!notification) {
            throw new Error('Notification not found');
        }
        
        return notification;
    }
    
    static async markAllAsRead(userId) {
        const notifications = await Notification.markAllAsRead(userId);
        return notifications;
    }
    
    static async deleteNotification(notificationId, userId) {
        const deleted = await Notification.delete(notificationId, userId);
        
        if (!deleted) {
            throw new Error('Notification not found');
        }
        
        return true;
    }
    
    static async getUnreadCount(userId) {
        const count = await Notification.getUnreadCount(userId);
        return count;
    }
    
    // Business event notifications
    static async notifyOrderCreated(userId, orderId, orderNumber) {
        return await this.createNotification(
            userId,
            'order',
            'Order Created',
            `Your order #${orderNumber} has been created successfully.`,
            { order_id: orderId, order_number: orderNumber }
        );
    }
    
    static async notifyOrderStatusChanged(userId, orderId, orderNumber, newStatus) {
        const statusMessages = {
            'processing': 'is now being processed',
            'confirmed': 'has been confirmed',
            'shipped': 'has been shipped',
            'delivered': 'has been delivered',
            'cancelled': 'has been cancelled'
        };
        
        const message = statusMessages[newStatus] || `status changed to ${newStatus}`;
        
        return await this.createNotification(
            userId,
            'order',
            `Order ${newStatus.charAt(0).toUpperCase() + newStatus.slice(1)}`,
            `Order #${orderNumber} ${message}.`,
            { order_id: orderId, order_number: orderNumber, status: newStatus }
        );
    }
    
    static async notifyPaymentReceived(userId, orderId, orderNumber, amount) {
        return await this.createNotification(
            userId,
            'payment',
            'Payment Received',
            `Payment of ₱${amount.toFixed(2)} for order #${orderNumber} has been received.`,
            { order_id: orderId, order_number: orderNumber, amount }
        );
    }
    
    static async notifyLowStock(ownerId, storeId, storeName, productName, currentStock) {
        return await this.createNotification(
            ownerId,
            'inventory',
            'Low Stock Alert',
            `${productName} in ${storeName} is running low (${currentStock} left).`,
            { store_id: storeId, product_name: productName, stock: currentStock }
        );
    }
    
    static async notifyNewOrder(ownerId, storeId, storeName, orderNumber) {
        return await this.createNotification(
            ownerId,
            'order',
            'New Order Received',
            `You have a new order #${orderNumber} in ${storeName}.`,
            { store_id: storeId, order_number: orderNumber }
        );
    }
    
    static async broadcastToUsers(userIds, type, title, message, data = null) {
        const notifications = [];
        for (const userId of userIds) {
            const notification = await this.createNotification(userId, type, title, message, data);
            notifications.push(notification);
        }
        return notifications;
    }
    
    static async cleanOldNotifications(daysOld = 30) {
        const deletedCount = await Notification.deleteOld(daysOld);
        return deletedCount;
    }
}

module.exports = NotificationService;