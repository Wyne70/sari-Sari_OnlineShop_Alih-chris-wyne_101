const Cart = require('../models/Cart');
const CartItem = require('../models/CartItem');
const Product = require('../models/Product');
const Store = require('../models/Store');
const { v4: uuidv4 } = require('uuid');

class CartService {
    static async getUserCarts(userId) {
        const carts = await Cart.findByUser(userId);
        return carts;
    }
    
    static async getCartById(cartId, userId) {
        const cart = await Cart.findById(cartId);
        
        if (!cart) {
            throw new Error('Cart not found');
        }
        
        // Check if cart belongs to user
        const userCart = await Cart.findByUser(userId);
        const ownsCart = userCart.some(c => c.id === cartId);
        
        if (!ownsCart) {
            throw new Error('Access denied');
        }
        
        const items = await CartItem.findByCart(cartId);
        
        return {
            ...cart,
            items
        };
    }
    
    static async addToCart(userId, storeId, productId, quantity) {
        // Validate product
        const product = await Product.findById(productId);
        if (!product) {
            throw new Error('Product not found');
        }
        
        if (!product.is_active) {
            throw new Error('Product is not available');
        }
        
        if (product.quantity < quantity) {
            throw new Error(`Only ${product.quantity} items available in stock`);
        }
        
        // Check if product belongs to store
        if (product.store_id !== storeId) {
            throw new Error('Product does not belong to this store');
        }
        
        // Get or create cart
        const cart = await Cart.createOrGet(userId, storeId);
        
        // Add item to cart
        const cartItem = await CartItem.add(cart.id, productId, quantity, product.price);
        
        // Update cart totals
        await Cart.updateTotals(cart.id);
        
        return cartItem;
    }
    
    static async updateCartItem(cartId, productId, quantity, userId) {
        // Verify cart ownership
        const userCarts = await Cart.findByUser(userId);
        const ownsCart = userCarts.some(c => c.id === cartId);
        
        if (!ownsCart) {
            throw new Error('Access denied');
        }
        
        if (quantity <= 0) {
            return await this.removeFromCart(cartId, productId, userId);
        }
        
        // Validate product stock
        const product = await Product.findById(productId);
        if (!product) {
            throw new Error('Product not found');
        }
        
        if (product.quantity < quantity) {
            throw new Error(`Only ${product.quantity} items available in stock`);
        }
        
        const updatedItem = await CartItem.updateQuantity(cartId, productId, quantity);
        
        if (!updatedItem) {
            throw new Error('Item not found in cart');
        }
        
        // Update cart totals
        await Cart.updateTotals(cartId);
        
        return updatedItem;
    }
    
    static async removeFromCart(cartId, productId, userId) {
        // Verify cart ownership
        const userCarts = await Cart.findByUser(userId);
        const ownsCart = userCarts.some(c => c.id === cartId);
        
        if (!ownsCart) {
            throw new Error('Access denied');
        }
        
        const removed = await CartItem.remove(cartId, productId);
        
        if (!removed) {
            throw new Error('Item not found in cart');
        }
        
        // Update cart totals
        await Cart.updateTotals(cartId);
        
        return true;
    }
    
    static async clearCart(cartId, userId) {
        // Verify cart ownership
        const userCarts = await Cart.findByUser(userId);
        const ownsCart = userCarts.some(c => c.id === cartId);
        
        if (!ownsCart) {
            throw new Error('Access denied');
        }
        
        const cleared = await Cart.clearCart(cartId);
        return cleared;
    }
    
    static async getCartSummary(cartId, userId) {
        const cart = await this.getCartById(cartId, userId);
        
        const summary = {
            subtotal: cart.total_amount || 0,
            shipping_fee: 0, // Calculate based on location
            tax: (cart.total_amount || 0) * 0.12, // 12% VAT
            total: (cart.total_amount || 0) + ((cart.total_amount || 0) * 0.12)
        };
        
        return summary;
    }
    
    static async mergeCarts(userId, anonymousCartItems) {
        // This is useful for merging guest cart with user cart after login
        for (const item of anonymousCartItems) {
            try {
                await this.addToCart(userId, item.store_id, item.product_id, item.quantity);
            } catch (error) {
                // Log error but continue with other items
                console.error('Failed to merge cart item:', error);
            }
        }
        
        const carts = await this.getUserCarts(userId);
        return carts;
    }
    
    static async validateCartForCheckout(cartId, userId) {
        const cart = await this.getCartById(cartId, userId);
        
        if (!cart.items || cart.items.length === 0) {
            throw new Error('Cart is empty');
        }
        
        // Validate each item's stock
        for (const item of cart.items) {
            const product = await Product.findById(item.product_id);
            
            if (!product || !product.is_active) {
                throw new Error(`Product ${item.product_name} is no longer available`);
            }
            
            if (product.quantity < item.quantity) {
                throw new Error(`Insufficient stock for ${product.name}. Only ${product.quantity} available`);
            }
        }
        
        return true;
    }
}

module.exports = CartService;