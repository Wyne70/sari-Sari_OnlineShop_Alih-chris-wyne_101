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

// SQLite fallback if PostgreSQL fails
let db = null;
let useSQLite = false;

pool.connect((err) => {
  if (err) {
    console.log('PostgreSQL not available, using SQLite fallback');
    useSQLite = true;
    const sqlite3 = require('sqlite3').verbose();
    db = new sqlite3.Database('./sari_sari.db');
    initSQLite();
  } else {
    console.log('✅ Connected to PostgreSQL');
    initPostgreSQL();
  }
});

function initPostgreSQL() {
  const queries = [
    `CREATE TABLE IF NOT EXISTS users (
      id UUID PRIMARY KEY,
      email VARCHAR(255) UNIQUE NOT NULL,
      password_hash VARCHAR(255) NOT NULL,
      full_name VARCHAR(255) NOT NULL,
      phone_number VARCHAR(20),
      role VARCHAR(50) NOT NULL,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )`,
    `CREATE TABLE IF NOT EXISTS products (
      id UUID PRIMARY KEY,
      owner_id UUID REFERENCES users(id),
      name VARCHAR(255) NOT NULL,
      description TEXT,
      price DECIMAL(10,2) NOT NULL,
      stock INTEGER DEFAULT 0,
      category VARCHAR(100),
      sku VARCHAR(100),
      brand VARCHAR(100),
      image_url VARCHAR(500),
      status VARCHAR(50) DEFAULT 'draft',
      is_deleted BOOLEAN DEFAULT false,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )`,
    `CREATE TABLE IF NOT EXISTS orders (
      id UUID PRIMARY KEY,
      order_number VARCHAR(50) UNIQUE,
      user_id UUID REFERENCES users(id),
      total_price DECIMAL(10,2) NOT NULL,
      status VARCHAR(50) DEFAULT 'pending',
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )`,
    `CREATE TABLE IF NOT EXISTS order_items (
      id UUID PRIMARY KEY,
      order_id UUID REFERENCES orders(id),
      product_id UUID REFERENCES products(id),
      quantity INTEGER NOT NULL,
      price DECIMAL(10,2) NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS carts (
      id UUID PRIMARY KEY,
      user_id UUID REFERENCES users(id),
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )`,
    `CREATE TABLE IF NOT EXISTS cart_items (
      id UUID PRIMARY KEY,
      cart_id UUID REFERENCES carts(id),
      product_id UUID REFERENCES products(id),
      quantity INTEGER NOT NULL,
      price_at_time DECIMAL(10,2) NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS wishlist (
      id UUID PRIMARY KEY,
      user_id UUID REFERENCES users(id),
      product_id UUID REFERENCES products(id),
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )`
  ];
  
  queries.forEach(query => pool.query(query).catch(e => console.log('Table exists or error:', e.message)));
}

function initSQLite() {
  db.serialize(() => {
    db.run(`CREATE TABLE IF NOT EXISTS users (
      id TEXT PRIMARY KEY,
      email TEXT UNIQUE,
      password_hash TEXT,
      full_name TEXT,
      phone_number TEXT,
      role TEXT,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP
    )`);
    db.run(`CREATE TABLE IF NOT EXISTS products (
      id TEXT PRIMARY KEY,
      owner_id TEXT,
      name TEXT,
      description TEXT,
      price REAL,
      stock INTEGER,
      category TEXT,
      sku TEXT,
      brand TEXT,
      image_url TEXT,
      status TEXT DEFAULT 'draft',
      is_deleted INTEGER DEFAULT 0,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      updated_at DATETIME DEFAULT CURRENT_TIMESTAMP
    )`);
    db.run(`CREATE TABLE IF NOT EXISTS orders (
      id TEXT PRIMARY KEY,
      order_number TEXT UNIQUE,
      user_id TEXT,
      total_price REAL,
      status TEXT DEFAULT 'pending',
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP
    )`);
    db.run(`CREATE TABLE IF NOT EXISTS order_items (
      id TEXT PRIMARY KEY,
      order_id TEXT,
      product_id TEXT,
      quantity INTEGER,
      price REAL
    )`);
    db.run(`CREATE TABLE IF NOT EXISTS carts (
      id TEXT PRIMARY KEY,
      user_id TEXT,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP
    )`);
    db.run(`CREATE TABLE IF NOT EXISTS cart_items (
      id TEXT PRIMARY KEY,
      cart_id TEXT,
      product_id TEXT,
      quantity INTEGER,
      price_at_time REAL
    )`);
    db.run(`CREATE TABLE IF NOT EXISTS wishlist (
      id TEXT PRIMARY KEY,
      user_id TEXT,
      product_id TEXT,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP
    )`);
    console.log('✅ SQLite tables created');
  });
}

// Middleware
app.use(cors({ origin: '*' }));
app.use(express.json());

// Image upload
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

// Auth middleware
const authenticate = async (req, res, next) => {
  const token = req.headers.authorization?.split(' ')[1];
  if (!token) return res.status(401).json({ success: false, error: 'No token' });
  try {
    const decoded = jwt.verify(token, 'secret123');
    if (useSQLite) {
      db.get('SELECT id, email, role, full_name FROM users WHERE id = ?', [decoded.userId], (err, user) => {
        if (!user) return res.status(401).json({ success: false });
        req.user = user;
        next();
      });
    } else {
      const result = await pool.query('SELECT id, email, role, full_name FROM users WHERE id = $1', [decoded.userId]);
      if (result.rows.length === 0) return res.status(401).json({ success: false });
      req.user = result.rows[0];
      next();
    }
  } catch (error) {
    res.status(401).json({ success: false, error: 'Invalid token' });
  }
};

const authorizeOwner = (req, res, next) => {
  if (req.user.role !== 'owner') {
    return res.status(403).json({ success: false, error: 'Owner only' });
  }
  next();
};

// ==================== AUTH ROUTES ====================
app.post('/api/auth/register', async (req, res) => {
  const { fullName, email, phoneNumber, password, role } = req.body;
  try {
    const hashedPassword = await bcrypt.hash(password, 10);
    const userId = uuidv4();
    const userRole = role === 'owner' ? 'owner' : 'customer';
    
    if (useSQLite) {
      db.run(`INSERT INTO users (id, email, password_hash, full_name, phone_number, role) VALUES (?, ?, ?, ?, ?, ?)`,
        [userId, email, hashedPassword, fullName, phoneNumber, userRole], (err) => {
          if (err) return res.status(400).json({ success: false, error: 'Email exists' });
          const token = jwt.sign({ userId, email, role: userRole }, 'secret123', { expiresIn: '7d' });
          res.json({ success: true, data: { token, user: { id: userId, email, full_name: fullName, role: userRole } } });
        });
    } else {
      const existing = await pool.query('SELECT id FROM users WHERE email = $1', [email]);
      if (existing.rows.length > 0) return res.status(400).json({ success: false, error: 'Email exists' });
      await pool.query(`INSERT INTO users (id, email, password_hash, full_name, phone_number, role) VALUES ($1, $2, $3, $4, $5, $6)`,
        [userId, email, hashedPassword, fullName, phoneNumber, userRole]);
      const token = jwt.sign({ userId, email, role: userRole }, 'secret123', { expiresIn: '7d' });
      res.json({ success: true, data: { token, user: { id: userId, email, full_name: fullName, role: userRole } } });
    }
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.post('/api/auth/login', async (req, res) => {
  const { email, password } = req.body;
  try {
    let user;
    if (useSQLite) {
      user = await new Promise((resolve) => {
        db.get('SELECT * FROM users WHERE email = ?', [email], (err, row) => resolve(row));
      });
    } else {
      const result = await pool.query('SELECT * FROM users WHERE email = $1', [email]);
      user = result.rows[0];
    }
    if (!user) return res.status(401).json({ success: false, error: 'Invalid credentials' });
    
    const valid = await bcrypt.compare(password, user.password_hash);
    if (!valid) return res.status(401).json({ success: false, error: 'Invalid credentials' });
    
    const token = jwt.sign({ userId: user.id, email: user.email, role: user.role }, 'secret123', { expiresIn: '7d' });
    res.json({ success: true, data: { token, user: { id: user.id, email: user.email, full_name: user.full_name, role: user.role } } });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== PRODUCT ROUTES ====================

// Get all published products (for customers)
app.get('/api/products', async (req, res) => {
  try {
    if (useSQLite) {
      db.all('SELECT * FROM products WHERE status = "published" AND is_deleted = 0 AND stock > 0 ORDER BY created_at DESC', (err, rows) => {
        res.json({ success: true, data: rows || [] });
      });
    } else {
      const result = await pool.query(`SELECT * FROM products WHERE status = 'published' AND is_deleted = false AND stock > 0 ORDER BY created_at DESC`);
      res.json({ success: true, data: result.rows });
    }
  } catch (error) {
    res.json({ success: true, data: [] });
  }
});

// Get owner's products
app.get('/api/owner/products', authenticate, authorizeOwner, async (req, res) => {
  try {
    if (useSQLite) {
      db.all('SELECT * FROM products WHERE owner_id = ? AND is_deleted = 0 ORDER BY created_at DESC', [req.user.id], (err, rows) => {
        res.json({ success: true, data: rows || [] });
      });
    } else {
      const result = await pool.query(`SELECT * FROM products WHERE owner_id = $1 AND is_deleted = false ORDER BY created_at DESC`, [req.user.id]);
      res.json({ success: true, data: result.rows });
    }
  } catch (error) {
    res.json({ success: true, data: [] });
  }
});

// Add product (with image upload)
app.post('/api/products', authenticate, authorizeOwner, upload.single('image'), async (req, res) => {
  try {
    const { name, description, price, stock, category, sku, brand, status } = req.body;
    const productId = uuidv4();
    const imageUrl = req.file ? `/uploads/${req.file.filename}` : null;
    const productStatus = status || 'draft';
    
    if (useSQLite) {
      db.run(`INSERT INTO products (id, owner_id, name, description, price, stock, category, sku, brand, image_url, status)
               VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
        [productId, req.user.id, name, description, price, stock, category, sku, brand, imageUrl, productStatus], (err) => {
          if (err) return res.status(500).json({ success: false, error: err.message });
          db.get('SELECT * FROM products WHERE id = ?', [productId], (err, product) => {
            res.status(201).json({ success: true, message: 'Product added', data: product });
          });
        });
    } else {
      await pool.query(`INSERT INTO products (id, owner_id, name, description, price, stock, category, sku, brand, image_url, status)
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)`,
        [productId, req.user.id, name, description, price, stock, category, sku, brand, imageUrl, productStatus]);
      const result = await pool.query('SELECT * FROM products WHERE id = $1', [productId]);
      res.status(201).json({ success: true, message: 'Product added', data: result.rows[0] });
    }
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Update product
app.put('/api/products/:id', authenticate, authorizeOwner, upload.single('image'), async (req, res) => {
  try {
    const { name, description, price, stock, category, sku, brand, status } = req.body;
    const productId = req.params.id;
    let imageUrl = req.file ? `/uploads/${req.file.filename}` : null;
    
    if (useSQLite) {
      let query = 'UPDATE products SET name=?, description=?, price=?, stock=?, category=?, sku=?, brand=?, status=?, updated_at=CURRENT_TIMESTAMP';
      let params = [name, description, price, stock, category, sku, brand, status];
      if (imageUrl) {
        query += ', image_url=?';
        params.push(imageUrl);
      }
      query += ' WHERE id=? AND owner_id=?';
      params.push(productId, req.user.id);
      
      db.run(query, params, (err) => {
        if (err) return res.status(500).json({ success: false, error: err.message });
        res.json({ success: true, message: 'Product updated' });
      });
    } else {
      let query = `UPDATE products SET name=$1, description=$2, price=$3, stock=$4, category=$5, sku=$6, brand=$7, status=$8, updated_at=CURRENT_TIMESTAMP`;
      let params = [name, description, price, stock, category, sku, brand, status];
      if (imageUrl) {
        query += `, image_url=$${params.length + 1}`;
        params.push(imageUrl);
      }
      query += ` WHERE id=$${params.length + 1} AND owner_id=$${params.length + 2}`;
      params.push(productId, req.user.id);
      await pool.query(query, params);
      res.json({ success: true, message: 'Product updated' });
    }
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Delete product (soft delete)
app.delete('/api/products/:id', authenticate, authorizeOwner, async (req, res) => {
  try {
    if (useSQLite) {
      db.run('UPDATE products SET is_deleted = 1 WHERE id = ? AND owner_id = ?', [req.params.id, req.user.id], (err) => {
        res.json({ success: true, message: 'Product deleted' });
      });
    } else {
      await pool.query('UPDATE products SET is_deleted = true WHERE id = $1 AND owner_id = $2', [req.params.id, req.user.id]);
      res.json({ success: true, message: 'Product deleted' });
    }
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Toggle product publish status
app.patch('/api/products/:id/status', authenticate, authorizeOwner, async (req, res) => {
  try {
    const { status } = req.body;
    if (useSQLite) {
      db.run('UPDATE products SET status = ? WHERE id = ? AND owner_id = ?', [status, req.params.id, req.user.id], (err) => {
        res.json({ success: true });
      });
    } else {
      await pool.query('UPDATE products SET status = $1 WHERE id = $2 AND owner_id = $3', [status, req.params.id, req.user.id]);
      res.json({ success: true });
    }
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== OWNER STATS ====================
app.get('/api/owner/stats', authenticate, authorizeOwner, async (req, res) => {
  try {
    let totalProducts = 0, totalOrders = 0, totalRevenue = 0, totalCustomers = 0, lowStockCount = 0, pendingOrders = 0;
    
    if (useSQLite) {
      db.get('SELECT COUNT(*) as count FROM products WHERE owner_id = ? AND is_deleted = 0', [req.user.id], (err, r) => totalProducts = r?.count || 0);
      db.get('SELECT COUNT(*) as count FROM orders', (err, r) => totalOrders = r?.count || 0);
      db.get('SELECT COALESCE(SUM(total_price), 0) as total FROM orders WHERE status = "delivered"', (err, r) => totalRevenue = r?.total || 0);
      db.get('SELECT COUNT(*) as count FROM users WHERE role = "customer"', (err, r) => totalCustomers = r?.count || 0);
      db.get('SELECT COUNT(*) as count FROM products WHERE owner_id = ? AND stock < 10 AND is_deleted = 0', [req.user.id], (err, r) => lowStockCount = r?.count || 0);
      db.get('SELECT COUNT(*) as count FROM orders WHERE status = "pending"', (err, r) => pendingOrders = r?.count || 0);
      
      setTimeout(() => {
        res.json({ success: true, data: { totalProducts, totalOrders, totalRevenue, totalCustomers, lowStockCount, pendingOrders } });
      }, 100);
    } else {
      const products = await pool.query('SELECT COUNT(*) FROM products WHERE owner_id = $1 AND is_deleted = false', [req.user.id]);
      const orders = await pool.query('SELECT COUNT(*) FROM orders');
      const revenue = await pool.query('SELECT COALESCE(SUM(total_price), 0) FROM orders WHERE status = \'delivered\'');
      const customers = await pool.query('SELECT COUNT(*) FROM users WHERE role = \'customer\'');
      const lowStock = await pool.query('SELECT COUNT(*) FROM products WHERE owner_id = $1 AND stock < 10 AND is_deleted = false', [req.user.id]);
      const pending = await pool.query('SELECT COUNT(*) FROM orders WHERE status = \'pending\'');
      
      res.json({
        success: true,
        data: {
          totalProducts: parseInt(products.rows[0].count),
          totalOrders: parseInt(orders.rows[0].count),
          totalRevenue: parseFloat(revenue.rows[0].coalesce),
          totalCustomers: parseInt(customers.rows[0].count),
          lowStockCount: parseInt(lowStock.rows[0].count),
          pendingOrders: parseInt(pending.rows[0].count)
        }
      });
    }
  } catch (error) {
    res.json({ success: true, data: { totalProducts: 0, totalOrders: 0, totalRevenue: 0, totalCustomers: 0, lowStockCount: 0, pendingOrders: 0 } });
  }
});

// Get customers
app.get('/api/owner/customers', authenticate, authorizeOwner, async (req, res) => {
  try {
    if (useSQLite) {
      db.all("SELECT id, full_name, email, phone_number, created_at FROM users WHERE role = 'customer' ORDER BY created_at DESC", (err, rows) => {
        res.json({ success: true, data: rows || [] });
      });
    } else {
      const result = await pool.query("SELECT id, full_name, email, phone_number, created_at FROM users WHERE role = 'customer' ORDER BY created_at DESC");
      res.json({ success: true, data: result.rows });
    }
  } catch (error) {
    res.json({ success: true, data: [] });
  }
});

// ==================== CART ROUTES ====================
app.get('/api/cart', authenticate, async (req, res) => {
  try {
    let cartId;
    if (useSQLite) {
      let cart = await new Promise(resolve => db.get('SELECT id FROM carts WHERE user_id = ?', [req.user.id], (err, row) => resolve(row)));
      if (!cart) {
        cartId = uuidv4();
        db.run('INSERT INTO carts (id, user_id) VALUES (?, ?)', [cartId, req.user.id]);
      } else {
        cartId = cart.id;
      }
      const items = await new Promise(resolve => db.all(`SELECT ci.*, p.name, p.price, p.image_url FROM cart_items ci JOIN products p ON ci.product_id = p.id WHERE ci.cart_id = ?`, [cartId], (err, rows) => resolve(rows || [])));
      res.json({ success: true, data: { items } });
    } else {
      let cart = await pool.query('SELECT id FROM carts WHERE user_id = $1', [req.user.id]);
      if (cart.rows.length === 0) {
        cartId = uuidv4();
        await pool.query('INSERT INTO carts (id, user_id) VALUES ($1, $2)', [cartId, req.user.id]);
      } else {
        cartId = cart.rows[0].id;
      }
      const items = await pool.query(`SELECT ci.*, p.name, p.price, p.image_url FROM cart_items ci JOIN products p ON ci.product_id = p.id WHERE ci.cart_id = $1`, [cartId]);
      res.json({ success: true, data: { items: items.rows } });
    }
  } catch (error) {
    res.json({ success: true, data: { items: [] } });
  }
});

app.post('/api/cart/items', authenticate, async (req, res) => {
  try {
    const { product_id, quantity } = req.body;
    let cartId;
    if (useSQLite) {
      let cart = await new Promise(resolve => db.get('SELECT id FROM carts WHERE user_id = ?', [req.user.id], (err, row) => resolve(row)));
      if (!cart) {
        cartId = uuidv4();
        db.run('INSERT INTO carts (id, user_id) VALUES (?, ?)', [cartId, req.user.id]);
      } else {
        cartId = cart.id;
      }
      const product = await new Promise(resolve => db.get('SELECT price FROM products WHERE id = ?', [product_id], (err, row) => resolve(row)));
      const itemId = uuidv4();
      db.run('INSERT INTO cart_items (id, cart_id, product_id, quantity, price_at_time) VALUES (?, ?, ?, ?, ?)', [itemId, cartId, product_id, quantity, product.price]);
      res.json({ success: true });
    } else {
      let cart = await pool.query('SELECT id FROM carts WHERE user_id = $1', [req.user.id]);
      if (cart.rows.length === 0) {
        cartId = uuidv4();
        await pool.query('INSERT INTO carts (id, user_id) VALUES ($1, $2)', [cartId, req.user.id]);
      } else {
        cartId = cart.rows[0].id;
      }
      const product = await pool.query('SELECT price FROM products WHERE id = $1', [product_id]);
      const itemId = uuidv4();
      await pool.query('INSERT INTO cart_items (id, cart_id, product_id, quantity, price_at_time) VALUES ($1, $2, $3, $4, $5)', [itemId, cartId, product_id, quantity, product.rows[0].price]);
      res.json({ success: true });
    }
  } catch (error) {
    res.status(500).json({ success: false });
  }
});

app.delete('/api/cart/items/:item_id', authenticate, async (req, res) => {
  try {
    if (useSQLite) {
      db.run('DELETE FROM cart_items WHERE id = ?', [req.params.item_id]);
    } else {
      await pool.query('DELETE FROM cart_items WHERE id = $1', [req.params.item_id]);
    }
    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ success: false });
  }
});

app.put('/api/cart/items/:item_id', authenticate, async (req, res) => {
  try {
    const { quantity } = req.body;
    if (useSQLite) {
      db.run('UPDATE cart_items SET quantity = ? WHERE id = ?', [quantity, req.params.item_id]);
    } else {
      await pool.query('UPDATE cart_items SET quantity = $1 WHERE id = $2', [quantity, req.params.item_id]);
    }
    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ success: false });
  }
});

// ==================== ORDER ROUTES ====================
app.post('/api/orders', authenticate, async (req, res) => {
  try {
    const { items, total_price } = req.body;
    const orderId = uuidv4();
    const orderNumber = 'ORD-' + Date.now();
    
    if (useSQLite) {
      db.run('INSERT INTO orders (id, order_number, user_id, total_price, status) VALUES (?, ?, ?, ?, ?)', [orderId, orderNumber, req.user.id, total_price, 'pending']);
      for (const item of items) {
        db.run('INSERT INTO order_items (id, order_id, product_id, quantity, price) VALUES (?, ?, ?, ?, ?)', [uuidv4(), orderId, item['product_id'], item['quantity'], item['price']]);
        db.run('UPDATE products SET stock = stock - ? WHERE id = ?', [item['quantity'], item['product_id']]);
      }
      db.run('DELETE FROM cart_items WHERE cart_id IN (SELECT id FROM carts WHERE user_id = ?)', [req.user.id]);
    } else {
      await pool.query('INSERT INTO orders (id, order_number, user_id, total_price, status) VALUES ($1, $2, $3, $4, $5)', [orderId, orderNumber, req.user.id, total_price, 'pending']);
      for (const item of items) {
        await pool.query('INSERT INTO order_items (id, order_id, product_id, quantity, price) VALUES ($1, $2, $3, $4, $5)', [uuidv4(), orderId, item['product_id'], item['quantity'], item['price']]);
        await pool.query('UPDATE products SET stock = stock - $1 WHERE id = $2', [item['quantity'], item['product_id']]);
      }
      await pool.query('DELETE FROM cart_items WHERE cart_id IN (SELECT id FROM carts WHERE user_id = $1)', [req.user.id]);
    }
    res.json({ success: true, data: { order_id: orderId, order_number: orderNumber } });
  } catch (error) {
    res.status(500).json({ success: false });
  }
});

app.get('/api/orders/user', authenticate, async (req, res) => {
  try {
    if (useSQLite) {
      db.all('SELECT * FROM orders WHERE user_id = ? ORDER BY created_at DESC', [req.user.id], (err, rows) => {
        res.json({ success: true, data: rows || [] });
      });
    } else {
      const result = await pool.query('SELECT * FROM orders WHERE user_id = $1 ORDER BY created_at DESC', [req.user.id]);
      res.json({ success: true, data: result.rows });
    }
  } catch (error) {
    res.json({ success: true, data: [] });
  }
});

app.get('/api/owner/orders', authenticate, authorizeOwner, async (req, res) => {
  try {
    if (useSQLite) {
      db.all(`SELECT o.*, u.full_name, u.email FROM orders o JOIN users u ON o.user_id = u.id ORDER BY o.created_at DESC`, (err, rows) => {
        res.json({ success: true, data: rows || [] });
      });
    } else {
      const result = await pool.query(`SELECT o.*, u.full_name, u.email FROM orders o JOIN users u ON o.user_id = u.id ORDER BY o.created_at DESC`);
      res.json({ success: true, data: result.rows });
    }
  } catch (error) {
    res.json({ success: true, data: [] });
  }
});

app.put('/api/owner/orders/:id/status', authenticate, authorizeOwner, async (req, res) => {
  try {
    const { status } = req.body;
    if (useSQLite) {
      db.run('UPDATE orders SET status = ? WHERE id = ?', [status, req.params.id]);
    } else {
      await pool.query('UPDATE orders SET status = $1 WHERE id = $2', [status, req.params.id]);
    }
    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ success: false });
  }
});

// ==================== WISHLIST ====================
app.get('/api/wishlist', authenticate, async (req, res) => {
  try {
    if (useSQLite) {
      db.all(`SELECT w.*, p.name, p.price, p.image_url FROM wishlist w JOIN products p ON w.product_id = p.id WHERE w.user_id = ?`, [req.user.id], (err, rows) => {
        res.json({ success: true, data: rows || [] });
      });
    } else {
      const result = await pool.query(`SELECT w.*, p.name, p.price, p.image_url FROM wishlist w JOIN products p ON w.product_id = p.id WHERE w.user_id = $1`, [req.user.id]);
      res.json({ success: true, data: result.rows });
    }
  } catch (error) {
    res.json({ success: true, data: [] });
  }
});

app.post('/api/wishlist', authenticate, async (req, res) => {
  try {
    const { product_id } = req.body;
    const wishlistId = uuidv4();
    if (useSQLite) {
      db.run('INSERT OR IGNORE INTO wishlist (id, user_id, product_id) VALUES (?, ?, ?)', [wishlistId, req.user.id, product_id]);
    } else {
      await pool.query('INSERT INTO wishlist (id, user_id, product_id) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING', [wishlistId, req.user.id, product_id]);
    }
    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ success: false });
  }
});

app.delete('/api/wishlist/:product_id', authenticate, async (req, res) => {
  try {
    if (useSQLite) {
      db.run('DELETE FROM wishlist WHERE user_id = ? AND product_id = ?', [req.user.id, req.params.product_id]);
    } else {
      await pool.query('DELETE FROM wishlist WHERE user_id = $1 AND product_id = $2', [req.user.id, req.params.product_id]);
    }
    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ success: false });
  }
});

// Health check
app.get('/health', (req, res) => {
  res.json({ status: 'healthy', timestamp: new Date().toISOString() });
});

app.listen(PORT, '0.0.0.0', () => {
  console.log(`\n✅ Complete Server running on http://localhost:${PORT}`);
  console.log(`📌 Product Management: POST /api/products`);
  console.log(`📌 Published Products: GET /api/products`);
  console.log(`📌 Owner Products: GET /api/owner/products`);
  console.log(`\n🔐 Role-based access active\n`);
});
