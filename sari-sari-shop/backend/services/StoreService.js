const Store = require('../models/Store');
const Product = require('../models/Product');
const Order = require('../models/Order');
const { v4: uuidv4 } = require('uuid');

class StoreService {
    static async createStore(storeData, ownerId) {
        const newStore = {
            id: uuidv4(),
            owner_id: ownerId,
            ...storeData
        };
        
        // Check if store with same slug exists
        const existingStore = await Store.findBySlug(newStore.store_slug);
        if (existingStore) {
            throw new Error('Store slug already exists');
        }
        
        const store = await Store.create(newStore);
        return store;
    }
    
    static async getAllStores(filters, pagination) {
        const stores = await Store.findAll(filters, pagination);
        return stores;
    }
    
    static async getStoreById(id) {
        const store = await Store.findById(id);
        if (!store) {
            throw new Error('Store not found');
        }
        return store;
    }
    
    static async getStoreBySlug(slug) {
        const store = await Store.findBySlug(slug);
        if (!store) {
            throw new Error('Store not found');
        }
        return store;
    }
    
    static async updateStore(id, updateData, requestingUser) {
        const store = await Store.findById(id);
        
        if (!store) {
            throw new Error('Store not found');
        }
        
        // Check ownership
        if (store.owner_id !== requestingUser.id && requestingUser.role !== 'admin') {
            throw new Error('Access denied');
        }
        
        const updatedStore = await Store.update(id, updateData);
        return updatedStore;
    }
    
    static async deleteStore(id, requestingUser) {
        const store = await Store.findById(id);
        
        if (!store) {
            throw new Error('Store not found');
        }
        
        if (store.owner_id !== requestingUser.id && requestingUser.role !== 'admin') {
            throw new Error('Access denied');
        }
        
        await Store.delete(id);
        return true;
    }
    
    static async getStoreProducts(storeId, filters, pagination) {
        const store = await Store.findById(storeId);
        if (!store) {
            throw new Error('Store not found');
        }
        
        const products = await Product.findByStoreId(storeId, filters, pagination);
        return products;
    }
    
    static async getStoreAnalytics(storeId, startDate, endDate, requestingUser) {
        const store = await Store.findById(storeId);
        
        if (!store) {
            throw new Error('Store not found');
        }
        
        if (store.owner_id !== requestingUser.id && requestingUser.role !== 'admin') {
            throw new Error('Access denied');
        }
        
        const salesAnalytics = await Order.getSalesAnalytics(storeId, startDate, endDate);
        const lowStock = await Product.getLowStock(storeId);
        const bestSelling = await Product.getBestSelling(storeId, 10);
        const totalProducts = (await Product.findByStoreId(storeId, {})).length;
        const totalOrders = (await Order.findByStore(storeId, {})).length;
        
        return {
            sales_analytics: salesAnalytics,
            low_stock_products: lowStock,
            best_selling_products: bestSelling,
            total_products: totalProducts,
            total_orders: totalOrders
        };
    }
    
    static async toggleStoreStatus(storeId, requestingUser) {
        const store = await Store.findById(storeId);
        
        if (!store) {
            throw new Error('Store not found');
        }
        
        if (store.owner_id !== requestingUser.id) {
            throw new Error('Access denied');
        }
        
        const updatedStore = await Store.update(storeId, { is_open: !store.is_open });
        return updatedStore;
    }
    
    static async getOwnerStores(ownerId) {
        const stores = await Store.findByOwnerId(ownerId);
        return stores;
    }
}

module.exports = StoreService;