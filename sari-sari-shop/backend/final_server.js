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

// PostgreSQL connection
const pool = new Pool({
  host: 'localhost',
  port: 5432,
  user: 'sari_admin',
  password: 'SariStrongPass2024!',
  database: 'sari_sari_shop',
});

// Test database connection
pool.connect((err, client, release) => {
  if (err) {
    console.error('❌ Database connection error:', err);
  } else {
    console.log('✅ Connected to PostgreSQL');
    release();
  }
});

// Middleware
app.use(cors({ origin: '*' }));
app.use(express.json());

// Image upload setup
const uploadDir = path.join(__dirname, 'uploads');
if (!fs.existsSync(uploadDir)) fs.mkdirSync(uploadDir, { recursive: true });

const storage = multer.diskStorage({
  destination: (req, file, cb) => cb(null, uploadDir),
  filename: (req, file, cb) => {
    const ext = path.extname(file.originalname);
    cb(null, `${Date.now()}-${uuidv4()}${ext}`);
  }
});

const upload = multer({ 
  storage, 
  limits: { fileSize: 5 * 1024 * 1024 },
  fileFilter: (req, file, cb) => {
    const allowedTypes = /jpeg|jpg|png|gif|webp/;
    const extname = allowedTypes.test(path.extname(file.originalname).toLowerCase());
    const mimetype = allowedTypes.test(file.mimetype);
    if (extname && mimetype) return cb(null, true);
    cb(new Error('Only images are allowed'));
  }
});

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

// ==================== AUTH ROUTES ====================
app.post('/api/auth/register', async (req, res) => {
  const { fullName, email, phoneNumber, password, role } = req.body;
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
      [userId, email, passwordHash, fullName, phoneNumber, role]
    );
    
    const token = jwt.sign({ userId, email, role }, 'secret123', { expiresIn: '7d' });
    
    res.status(201).json({
      success: true,
      data: { token, user: { id: userId, email, full_name: fullName, role } }
    });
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

app.get('/api/auth/me', authenticate, async (req, res) => {
  res.json({ success: true, data: { user: req.user } });
});

// ==================== PRODUCT ROUTES (SHARED DATABASE) ====================

// PUBLIC - Get all available products for customers
app.get('/api/products', async (req, res) => {
  try {
    const result = await pool.query(
      `SELECT id, name, description, price, stock, image_url, created_at 
       FROM products 
       WHERE status = 'published' AND stock > 0 AND is_deleted = false 
       ORDER BY created_at DESC`
    );
    res.json({ success: true, data: result.rows });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// OWNER ONLY - Get all products (including unpublished/deleted)
app.get('/api/owner/products', authenticate, authorizeOwner, async (req, res) => {
  try {
    const result = await pool.query(
      'SELECT * FROM products WHERE owner_id = $1 ORDER BY created_at DESC',
      [req.user.id]
    );
    res.json({ success: true, data: result.rows });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// OWNER ONLY - Add product with image upload
app.post('/api/products', authenticate, authorizeOwner, upload.single('image'), async (req, res) => {
  try {
    const { name, description, price, stock, category, sku, brand } = req.body;
    
    if (!name || !price || !stock) {
      return res.status(400).json({ success: false, error: 'Name, price, and stock are required' });
    }
    
    const productId = uuidv4();
    const imageUrl = req.file ? `/uploads/${req.file.filename}` : null;
    
    await pool.query(
      `INSERT INTO products (id, owner_id, name, description, price, stock, category, sku, brand, image_url, status, is_deleted)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, 'published', false)`,
      [productId, req.user.id, name, description, price, stock, category, sku, brand, imageUrl]
    );
    
    // Return the new product so customer sees it immediately
    const newProduct = await pool.query('SELECT * FROM products WHERE id = $1', [productId]);
    
    res.status(201).json({ 
      success: true, 
      message: 'Product added successfully',
      data: newProduct.rows[0]
    });
  } catch (error) {
    console.error('Add product error:', error);
    res.status(500).json({ success: false, error: error.message });
  }
});

// OWNER ONLY - Update product
app.put('/api/products/:id', authenticate, authorizeOwner, upload.single('image'), async (req, res) => {
  try {
    const { name, description, price, stock, status } = req.body;
    const productId = req.params.id;
    
    let imageUrl = null;
    if (req.file) {
      imageUrl = `/uploads/${req.file.filename}`;
    }
    
    if (imageUrl) {
      await pool.query(
        'UPDATE products SET name=$1, description=$2, price=$3, stock=$4, status=$5, image_url=$6 WHERE id=$7 AND owner_id=$8',
        [name, description, price, stock, status, imageUrl, productId, req.user.id]
      );
    } else {
      await pool.query(
        'UPDATE products SET name=$1, description=$2, price=$3, stock=$4, status=$5 WHERE id=$6 AND owner_id=$7',
        [name, description, price, stock, status, productId, req.user.id]
      );
    }
    
    res.json({ success: true, message: 'Product updated' });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// OWNER ONLY - Delete product (soft delete)
app.delete('/api/products/:id', authenticate, authorizeOwner, async (req, res) => {
  try {
    await pool.query(
      'UPDATE products SET is_deleted = true WHERE id = $1 AND owner_id = $2',
      [req.params.id, req.user.id]
    );
    res.json({ success: true, message: 'Product deleted' });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== ORDER ROUTES ====================

// CUSTOMER ONLY - Create order
app.post('/api/orders', authenticate, async (req, res) => {
  try {
    const { items, total_price } = req.body;
    const orderId = uuidv4();
    const orderNumber = 'ORD-' + Date.now();
    
    await pool.query(
      'INSERT INTO orders (id, order_number, user_id, total_price, status) VALUES ($1, $2, $3, $4, $5)',
      [orderId, orderNumber, req.user.id, total_price, 'pending']
    );
    
    for (const item of items) {
      await pool.query(
        'INSERT INTO order_items (id, order_id, product_id, quantity, price) VALUES ($1, $2, $3, $4, $5)',
        [uuidv4(), orderId, item['product_id'], item['quantity'], item['price']]
      );
      // Update stock
      await pool.query('UPDATE products SET stock = stock - $1 WHERE id = $2', [item['quantity'], item['product_id']]);
    }
    
    res.json({ success: true, data: { order_id: orderId, order_number: orderNumber } });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// CUSTOMER ONLY - Get user orders
app.get('/api/orders/user', authenticate, async (req, res) => {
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

// OWNER ONLY - Get all orders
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

// OWNER ONLY - Update order status
app.put('/api/owner/orders/:id/status', authenticate, authorizeOwner, async (req, res) => {
  try {
    const { status } = req.body;
    await pool.query('UPDATE orders SET status = $1 WHERE id = $2', [status, req.params.id]);
    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== OWNER STATS ====================
app.get('/api/owner/stats', authenticate, authorizeOwner, async (req, res) => {
  try {
    const products = await pool.query('SELECT COUNT(*) FROM products WHERE owner_id = $1 AND is_deleted = false', [req.user.id]);
    const orders = await pool.query('SELECT COUNT(*) FROM orders');
    const revenue = await pool.query('SELECT COALESCE(SUM(total_price), 0) FROM orders WHERE status = "delivered"');
    const customers = await pool.query('SELECT COUNT(*) FROM users WHERE role = "customer"');
    const lowStock = await pool.query('SELECT COUNT(*) FROM products WHERE owner_id = $1 AND stock < 10 AND is_deleted = false', [req.user.id]);
    
    res.json({
      success: true,
      data: {
        totalProducts: parseInt(products.rows[0].count),
        totalOrders: parseInt(orders.rows[0].count),
        totalRevenue: parseFloat(revenue.rows[0].coalesce),
        totalCustomers: parseInt(customers.rows[0].count),
        lowStockCount: parseInt(lowStock.rows[0].count)
      }
    });
  } catch (error) {
    res.json({ success: true, data: { totalProducts: 0, totalOrders: 0, totalRevenue: 0, totalCustomers: 0, lowStockCount: 0 } });
  }
});

// OWNER ONLY - Get customers
app.get('/api/owner/customers', authenticate, authorizeOwner, async (req, res) => {
  try {
    const result = await pool.query(
      "SELECT id, full_name, email, phone_number, created_at FROM users WHERE role = 'customer' ORDER BY created_at DESC"
    );
    res.json({ success: true, data: result.rows });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Health check
app.get('/health', (req, res) => {
  res.json({ status: 'healthy', timestamp: new Date().toISOString() });
});

app.listen(PORT, '0.0.0.0', () => {
  console.log(`\n✅ SariSari Shop Server Running on http://localhost:${PORT}`);
  console.log(`📌 Register: POST /api/auth/register`);
  console.log(`📌 Login: POST /api/auth/login`);
  console.log(`📌 Products (Public): GET /api/products`);
  console.log(`📌 Products (Owner): POST /api/products`);
  console.log(`🔐 Role-based access control active\n`);
});
