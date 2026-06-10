const Order = require('../models/Order');
const OrderItem = require('../models/OrderItem');
const Cart = require('../models/Cart');
const CartItem = require('../models/CartItem');
const Product = require('../models/Product');
const Store = require('../models/Store');
const { v4: uuidv4 } = require('uuid');
const { generateOrderNumber } = require('../utils/helpers');

class OrderService {
    static async createOrder(userId, cartId, orderData) {
        // Get cart details
        const cart = await Cart.findById(cartId);
        if (!cart) {
            throw new Error('Cart not found');
        }
        
        // Verify cart belongs to user
        if (cart.user_id !== userId) {
            throw new Error('Access denied');
        }
        
        const cartItems = await CartItem.findByCart(cartId);
        if (cartItems.length === 0) {
            throw new Error('Cart is empty');
        }
        
        // Validate stock for all items
        for (const item of cartItems) {
            const product = await Product.findById(item.product_id);
            if (!product || product.quantity < item.quantity) {
                throw new Error(`Insufficient stock for product ${item.product_id}`);
            }
        }
        
        // Calculate totals
        const subtotal = cart.total_amount;
        const shipping_fee = orderData.shipping_fee || 0;
        const tax = subtotal * 0.12; // 12% VAT
        const discount = orderData.discount || 0;
        const total_amount = subtotal + shipping_fee + tax - discount;
        
        // Create order
        const orderId = uuidv4();
        const order = await Order.create({
            id: orderId,
            user_id: userId,
            store_id: cart.store_id,
            subtotal,
            shipping_fee,
            tax,
            discount,
            total_amount,
            notes: orderData.notes,
            shipping_address: orderData.shipping_address,
            billing_address: orderData.billing_address
        });
        
        // Create order items and deduct stock
        for (const item of cartItems) {
            const product = await Product.findById(item.product_id);
            
            await OrderItem.create(
                orderId,
                item.product_id,
                product.name,
                product.sku,
                item.quantity,
                item.price_at_time
            );
            
            // Deduct stock
            await Product.updateStock(item.product_id, -item.quantity);
        }
        
        // Clear cart
        await Cart.clearCart(cartId);
        
        return order;
    }
    
    static async getOrderById(orderId, userId, userRole) {
        const order = await Order.findById(orderId);
        
        if (!order) {
            throw new Error('Order not found');
        }
        
        // Check permissions
        if (order.user_id !== userId && userRole !== 'admin') {
            const store = await Store.findById(order.store_id);
            if (store.owner_id !== userId) {
                throw new Error('Access denied');
            }
        }
        
        const items = await OrderItem.findByOrder(orderId);
        
        return {
            ...order,
            items
        };
    }
    
    static async getUserOrders(userId, filters, pagination) {
        const orders = await Order.findByUser(userId, filters, pagination);
        return orders;
    }
    
    static async getStoreOrders(storeId, userId, filters, pagination) {
        const store = await Store.findById(storeId);
        
        if (!store || store.owner_id !== userId) {
            throw new Error('Access denied');
        }
        
        const orders = await Order.findByStore(storeId, filters, pagination);
        return orders;
    }
    
    static async updateOrderStatus(orderId, newStatus, userId, reason = null) {
        const order = await Order.findById(orderId);
        
        if (!order) {
            throw new Error('Order not found');
        }
        
        const store = await Store.findById(order.store_id);
        
        // Check permissions
        if (store.owner_id !== userId && userId !== order.user_id) {
            throw new Error('Access denied');
        }
        
        // Validate status transition
        const validTransitions = {
            'pending': ['processing', 'cancelled'],
            'processing': ['confirmed', 'cancelled'],
            'confirmed': ['shipped', 'cancelled'],
            'shipped': ['delivered', 'cancelled'],
            'delivered': [],
            'cancelled': [],
            'refunded': [],
            'disputed': ['refunded']
        };
        
        if (!validTransitions[order.status].includes(newStatus)) {
            throw new Error(`Invalid status transition from ${order.status} to ${newStatus}`);
        }
        
        const updatedOrder = await Order.updateStatus(orderId, newStatus, reason);
        
        // If order is cancelled, restore stock
        if (newStatus === 'cancelled') {
            const items = await OrderItem.findByOrder(orderId);
            for (const item of items) {
                await Product.updateStock(item.product_id, item.quantity);
            }
        }
        
        return updatedOrder;
    }
    
    static async cancelOrder(orderId, userId, reason = null) {
        const order = await Order.findById(orderId);
        
        if (!order) {
            throw new Error('Order not found');
        }
        
        // Only buyer can cancel pending orders
        if (order.user_id !== userId) {
            throw new Error('Access denied');
        }
        
        if (order.status !== 'pending') {
            throw new Error('Only pending orders can be cancelled');
        }
        
        const updatedOrder = await Order.updateStatus(orderId, 'cancelled', reason || 'Cancelled by user');
        
        // Restore stock
        const items = await OrderItem.findByOrder(orderId);
        for (const item of items) {
            await Product.updateStock(item.product_id, item.quantity);
        }
        
        return updatedOrder;
    }
    
    static async getOrderAnalytics(storeId, userId, startDate, endDate) {
        const store = await Store.findById(storeId);
        
        if (!store || store.owner_id !== userId) {
            throw new Error('Access denied');
        }
        
        const salesData = await Order.getSalesAnalytics(storeId, startDate, endDate);
        
        // Calculate totals
        const totalSales = salesData.reduce((sum, day) => sum + parseFloat(day.total_sales), 0);
        const totalOrders = salesData.reduce((sum, day) => sum + parseInt(day.total_orders), 0);
        const averageOrderValue = totalOrders > 0 ? totalSales / totalOrders : 0;
        
        return {
            summary: {
                total_sales: totalSales,
                total_orders: totalOrders,
                average_order_value: averageOrderValue,
                cancelled_orders: salesData.reduce((sum, day) => sum + parseInt(day.cancelled_orders), 0)
            },
            daily_data: salesData
        };
    }
    
    static async getOrderByNumber(orderNumber) {
        const order = await Order.findByOrderNumber(orderNumber);
        
        if (!order) {
            throw new Error('Order not found');
        }
        
        const items = await OrderItem.findByOrder(order.id);
        
        return {
            ...order,
            items
        };
    }
}

module.exports = OrderService;