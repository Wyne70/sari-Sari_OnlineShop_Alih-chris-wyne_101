const express = require('express');
const cors = require('cors');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const { Pool } = require('pg');
const multer = require('multer');
const path = require('path');
const fs = require('fs');
const { v4: uuidv4 } = require('uuid');

const app = express();
const PORT = 3000;

const pool = new Pool({
  host: 'localhost',
  port: 5432,
  user: 'sari_admin',
  password: 'SariStrongPass2024!',
  database: 'sari_sari_shop',
});

app.use(cors({ origin: '*' }));
app.use(express.json());

// Create uploads directory
const uploadDir = path.join(__dirname, 'uploads');
if (!fs.existsSync(uploadDir)) fs.mkdirSync(uploadDir, { recursive: true });

const storage = multer.diskStorage({
  destination: (req, file, cb) => cb(null, uploadDir),
  filename: (req, file, cb) => {
    const ext = path.extname(file.originalname);
    cb(null, `${Date.now()}-${uuidv4()}${ext}`);
  }
});
const upload = multer({ storage, limits: { fileSize: 5 * 1024 * 1024 } });
app.use('/uploads', express.static(uploadDir));

// ==================== MIDDLEWARE ====================
const authenticate = async (req, res, next) => {
  const token = req.headers.authorization?.split(' ')[1];
  if (!token) {
    return res.status(401).json({ success: false, error: 'No token provided' });
  }
  try {
    const decoded = jwt.verify(token, 'secret123');
    const result = await pool.query('SELECT id, email, role, full_name FROM users WHERE id = $1', [decoded.userId]);
    if (result.rows.length === 0) {
      return res.status(401).json({ success: false, error: 'User not found' });
    }
    req.user = result.rows[0];
    next();
  } catch (error) {
    return res.status(401).json({ success: false, error: 'Invalid token' });
  }
};

const authorizeOwner = (req, res, next) => {
  if (req.user.role !== 'owner') {
    return res.status(403).json({ success: false, error: 'Access denied. Owner only.' });
  }
  next();
};

const authorizeCustomer = (req, res, next) => {
  if (req.user.role !== 'customer') {
    return res.status(403).json({ success: false, error: 'Access denied. Customer only.' });
  }
  next();
};

// ==================== AUTH ROUTES ====================
app.post('/api/register/owner', async (req, res) => {
  const { fullName, email, phoneNumber, storeName, password } = req.body;
  try {
    const existing = await pool.query('SELECT id FROM users WHERE email = $1', [email]);
    if (existing.rows.length > 0) {
      return res.status(400).json({ success: false, error: 'Email already registered' });
    }
    
    const passwordHash = await bcrypt.hash(password, 10);
    const userId = uuidv4();
    
    await pool.query(
      `INSERT INTO users (id, email, password_hash, full_name, phone_number, role) 
       VALUES ($1, $2, $3, $4, $5, $6)`,
      [userId, email, passwordHash, fullName, phoneNumber, 'owner']
    );
    
    const storeId = uuidv4();
    await pool.query(
      `INSERT INTO stores (id, owner_id, name, description) 
       VALUES ($1, $2, $3, $4)`,
      [storeId, userId, storeName, `${storeName} - Your store`]
    );
    
    res.status(201).json({ success: true, message: 'Owner registered successfully' });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.post('/api/register/customer', async (req, res) => {
  const { fullName, email, phoneNumber, password } = req.body;
  try {
    const existing = await pool.query('SELECT id FROM users WHERE email = $1', [email]);
    if (existing.rows.length > 0) {
      return res.status(400).json({ success: false, error: 'Email already registered' });
    }
    
    const passwordHash = await bcrypt.hash(password, 10);
    const userId = uuidv4();
    
    await pool.query(
      `INSERT INTO users (id, email, password_hash, full_name, phone_number, role) 
       VALUES ($1, $2, $3, $4, $5, $6)`,
      [userId, email, passwordHash, fullName, phoneNumber, 'customer']
    );
    
    res.status(201).json({ success: true, message: 'Customer registered successfully' });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.post('/api/auth/login', async (req, res) => {
  const { email, password } = req.body;
  try {
    const result = await pool.query('SELECT * FROM users WHERE email = $1', [email]);
    if (result.rows.length === 0) {
      return res.status(401).json({ success: false, error: 'Invalid credentials' });
    }
    
    const user = result.rows[0];
    const valid = await bcrypt.compare(password, user.password_hash);
    if (!valid) {
      return res.status(401).json({ success: false, error: 'Invalid credentials' });
    }
    
    const token = jwt.sign(
      { userId: user.id, email: user.email, role: user.role },
      'secret123',
      { expiresIn: '7d' }
    );
    
    res.json({
      success: true,
      data: {
        token,
        user: {
          id: user.id,
          email: user.email,
          full_name: user.full_name,
          role: user.role
        }
      }
    });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== OWNER ONLY ROUTES ====================

// Product Management
app.post('/api/owner/products', authenticate, authorizeOwner, upload.array('images', 10), async (req, res) => {
  try {
    const { name, description, price, quantity, sku, brand } = req.body;
    
    const storeResult = await pool.query('SELECT id FROM stores WHERE owner_id = $1', [req.user.id]);
    if (storeResult.rows.length === 0) {
      return res.status(400).json({ success: false, error: 'Store not found' });
    }
    
    const productId = uuidv4();
    const slug = name.toLowerCase().replace(/[^a-z0-9]+/g, '-') + '-' + Date.now();
    
    await pool.query(
      `INSERT INTO products (id, store_id, name, slug, description, price, sku, brand, quantity, status)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, 'published')`,
      [productId, storeResult.rows[0].id, name, slug, description, price, sku, brand, quantity]
    );
    
    res.status(201).json({ success: true, message: 'Product created', data: { id: productId } });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.get('/api/owner/products', authenticate, authorizeOwner, async (req, res) => {
  try {
    const storeResult = await pool.query('SELECT id FROM stores WHERE owner_id = $1', [req.user.id]);
    if (storeResult.rows.length === 0) {
      return res.json({ success: true, data: [] });
    }
    
    const result = await pool.query(
      'SELECT * FROM products WHERE store_id = $1 ORDER BY created_at DESC',
      [storeResult.rows[0].id]
    );
    res.json({ success: true, data: result.rows });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.put('/api/owner/products/:id', authenticate, authorizeOwner, async (req, res) => {
  try {
    const { name, description, price, quantity, status } = req.body;
    await pool.query(
      'UPDATE products SET name=$1, description=$2, price=$3, quantity=$4, status=$5 WHERE id=$6',
      [name, description, price, quantity, status, req.params.id]
    );
    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.delete('/api/owner/products/:id', authenticate, authorizeOwner, async (req, res) => {
  try {
    await pool.query('DELETE FROM products WHERE id = $1', [req.params.id]);
    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Order Management
app.get('/api/owner/orders', authenticate, authorizeOwner, async (req, res) => {
  try {
    const result = await pool.query(`
      SELECT o.*, u.full_name, u.email 
      FROM orders o 
      JOIN users u ON o.user_id = u.id 
      ORDER BY o.created_at DESC
    `);
    res.json({ success: true, data: result.rows });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.put('/api/owner/orders/:id/status', authenticate, authorizeOwner, async (req, res) => {
  try {
    const { status } = req.body;
    await pool.query('UPDATE orders SET status = $1 WHERE id = $2', [status, req.params.id]);
    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Customer Management
app.get('/api/owner/customers', authenticate, authorizeOwner, async (req, res) => {
  try {
    const result = await pool.query(
      "SELECT id, email, full_name, phone_number, created_at FROM users WHERE role = 'customer' ORDER BY created_at DESC"
    );
    res.json({ success: true, data: result.rows });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Dashboard Stats
app.get('/api/owner/stats', authenticate, authorizeOwner, async (req, res) => {
  try {
    const storeResult = await pool.query('SELECT id FROM stores WHERE owner_id = $1', [req.user.id]);
    if (storeResult.rows.length === 0) {
      return res.json({ success: true, data: { totalProducts: 0, totalOrders: 0, totalRevenue: 0, totalCustomers: 0 } });
    }
    
    const storeId = storeResult.rows[0].id;
    const products = await pool.query('SELECT COUNT(*) FROM products WHERE store_id = $1', [storeId]);
    const orders = await pool.query('SELECT COUNT(*) FROM orders WHERE store_id = $1', [storeId]);
    const revenue = await pool.query('SELECT COALESCE(SUM(total_amount), 0) FROM orders WHERE store_id = $1 AND status = "completed"', [storeId]);
    const customers = await pool.query('SELECT COUNT(DISTINCT user_id) FROM orders WHERE store_id = $1', [storeId]);
    
    res.json({
      success: true,
      data: {
        totalProducts: parseInt(products.rows[0].count),
        totalOrders: parseInt(orders.rows[0].count),
        totalRevenue: parseFloat(revenue.rows[0].coalesce),
        totalCustomers: parseInt(customers.rows[0].count)
      }
    });
  } catch (error) {
    res.json({ success: true, data: { totalProducts: 0, totalOrders: 0, totalRevenue: 0, totalCustomers: 0 } });
  }
});

// ==================== CUSTOMER ONLY ROUTES ====================

// Public Products
app.get('/api/products', async (req, res) => {
  try {
    const result = await pool.query(
      "SELECT * FROM products WHERE status = 'published' AND quantity > 0 ORDER BY created_at DESC"
    );
    res.json({ success: true, data: result.rows });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Cart
app.get('/api/cart', authenticate, authorizeCustomer, async (req, res) => {
  try {
    let cart = await pool.query('SELECT id FROM carts WHERE user_id = $1', [req.user.id]);
    if (cart.rows.length === 0) {
      cart = await pool.query('INSERT INTO carts (id, user_id) VALUES ($1, $2) RETURNING id', [uuidv4(), req.user.id]);
    }
    
    const items = await pool.query(`
      SELECT ci.*, p.name, p.price 
      FROM cart_items ci 
      JOIN products p ON ci.product_id = p.id 
      WHERE ci.cart_id = $1
    `, [cart.rows[0].id]);
    
    res.json({ success: true, data: { items: items.rows } });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.post('/api/cart/items', authenticate, authorizeCustomer, async (req, res) => {
  try {
    const { product_id, quantity } = req.body;
    let cart = await pool.query('SELECT id FROM carts WHERE user_id = $1', [req.user.id]);
    if (cart.rows.length === 0) {
      cart = await pool.query('INSERT INTO carts (id, user_id) VALUES ($1, $2) RETURNING id', [uuidv4(), req.user.id]);
    }
    
    const product = await pool.query('SELECT price FROM products WHERE id = $1', [product_id]);
    await pool.query(
      'INSERT INTO cart_items (id, cart_id, product_id, quantity, price_at_time) VALUES ($1, $2, $3, $4, $5)',
      [uuidv4(), cart.rows[0].id, product_id, quantity, product.rows[0].price]
    );
    
    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.delete('/api/cart/items/:item_id', authenticate, authorizeCustomer, async (req, res) => {
  try {
    await pool.query('DELETE FROM cart_items WHERE id = $1', [req.params.item_id]);
    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Orders
app.post('/api/orders', authenticate, authorizeCustomer, async (req, res) => {
  try {
    const { cart_id, total_amount } = req.body;
    const orderId = uuidv4();
    
    await pool.query(
      `INSERT INTO orders (id, user_id, total_amount, status) 
       VALUES ($1, $2, $3, 'pending')`,
      [orderId, req.user.id, total_amount]
    );
    
    await pool.query('DELETE FROM cart_items WHERE cart_id = $1', [cart_id]);
    res.json({ success: true, data: { order_id: orderId } });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.get('/api/orders/user', authenticate, authorizeCustomer, async (req, res) => {
  try {
    const result = await pool.query(
      'SELECT * FROM orders WHERE user_id = $1 ORDER BY created_at DESC',
      [req.user.id]
    );
    res.json({ success: true, data: result.rows });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Health Check
app.get('/health', (req, res) => {
  res.json({ status: 'healthy', timestamp: new Date().toISOString() });
});

app.listen(PORT, '0.0.0.0', () => {
  console.log(`\n✅ Server running on http://localhost:${PORT}`);
  console.log(`👑 Owner routes: /api/owner/*`);
  console.log(`👤 Customer routes: /api/cart, /api/orders`);
  console.log(`🔐 Role-based access control active\n`);
});
