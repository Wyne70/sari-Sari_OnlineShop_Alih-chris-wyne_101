const express = require('express');
const cors = require('cors');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const { Pool } = require('pg');
const multer = require('multer');
const path = require('path');
const fs = require('fs');
const { v4: uuidv4 } = require('uuid');
const http = require('http');
const socketIo = require('socket.io');

const app = express();
const server = http.createServer(app);
const io = socketIo(server, { cors: { origin: '*' } });
const PORT = 3000;

// Database connection
const pool = new Pool({
  host: 'localhost',
  port: 5432,
  user: 'sari_admin',
  password: 'SariStrongPass2024!',
  database: 'sari_sari_shop',
});

// Create uploads directory
const uploadDir = path.join(__dirname, 'uploads');
if (!fs.existsSync(uploadDir)) fs.mkdirSync(uploadDir, { recursive: true });

// Multer config
const storage = multer.diskStorage({
  destination: (req, file, cb) => cb(null, uploadDir),
  filename: (req, file, cb) => {
    const ext = path.extname(file.originalname);
    cb(null, `${Date.now()}-${uuidv4()}${ext}`);
  }
});
const upload = multer({ storage, limits: { fileSize: 5 * 1024 * 1024 } });

app.use(cors({ origin: '*' }));
app.use(express.json());
app.use('/uploads', express.static(uploadDir));

// Auth middleware
const authenticate = async (req, res, next) => {
  const token = req.headers.authorization?.split(' ')[1];
  if (!token) return res.status(401).json({ success: false, error: 'No token' });
  try {
    const decoded = jwt.verify(token, 'secret123');
    const result = await pool.query('SELECT id, email, role FROM users WHERE id = $1', [decoded.userId]);
    if (result.rows.length === 0) return res.status(401).json({ success: false });
    req.user = result.rows[0];
    next();
  } catch {
    res.status(401).json({ success: false, error: 'Invalid token' });
  }
};

// Socket.io - Real-time Chat
io.on('connection', (socket) => {
  console.log('User connected:', socket.id);
  
  socket.on('join', (userId) => {
    socket.join(`user_${userId}`);
    console.log(`User ${userId} joined room`);
  });
  
  socket.on('send_message', async (data) => {
    const { sender_id, receiver_id, message } = data;
    
    // Save message to database
    const messageId = uuidv4();
    await pool.query(
      'INSERT INTO messages (id, sender_id, receiver_id, message) VALUES ($1, $2, $3, $4)',
      [messageId, sender_id, receiver_id, message]
    );
    
    // Emit to receiver
    io.to(`user_${receiver_id}`).emit('new_message', {
      id: messageId,
      sender_id,
      message,
      created_at: new Date().toISOString()
    });
    
    // Create notification for receiver
    await pool.query(
      'INSERT INTO notifications (id, user_id, type, title, message) VALUES ($1, $2, $3, $4, $5)',
      [uuidv4(), receiver_id, 'message', 'New Message', message.substring(0, 50)]
    );
  });
  
  socket.on('disconnect', () => {
    console.log('User disconnected:', socket.id);
  });
});

// ==================== AUTH ====================
app.post('/api/auth/login', async (req, res) => {
  const { email, password } = req.body;
  try {
    const result = await pool.query('SELECT * FROM users WHERE email = $1', [email]);
    if (result.rows.length === 0) return res.status(401).json({ success: false, error: 'Invalid credentials' });
    const user = result.rows[0];
    const valid = await bcrypt.compare(password, user.password_hash);
    if (!valid) return res.status(401).json({ success: false, error: 'Invalid credentials' });
    const token = jwt.sign({ userId: user.id, email: user.email, role: user.role }, 'secret123', { expiresIn: '7d' });
    res.json({ success: true, data: { user: { id: user.id, email, first_name: user.first_name, last_name: user.last_name, role: user.role }, token } });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.post('/api/auth/register', async (req, res) => {
  const { email, password, first_name, last_name, phone_number, address } = req.body;
  try {
    const existing = await pool.query('SELECT id FROM users WHERE email = $1', [email]);
    if (existing.rows.length > 0) return res.status(400).json({ success: false, error: 'Email exists' });
    const hash = await bcrypt.hash(password, 10);
    const userId = uuidv4();
    await pool.query(
      'INSERT INTO users (id, email, password_hash, first_name, last_name, phone_number, address, role) VALUES ($1, $2, $3, $4, $5, $6, $7, $8)',
      [userId, email, hash, first_name, last_name, phone_number, address, 'customer']
    );
    const token = jwt.sign({ userId, email, role: 'customer' }, 'secret123', { expiresIn: '7d' });
    res.json({ success: true, data: { user: { id: userId, email, first_name, last_name, role: 'customer' }, token } });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==================== PRODUCTS (Customer) ====================
app.get('/api/products', async (req, res) => {
  const { category, search } = req.query;
  let query = `
    SELECT p.*, c.name as category_name,
      (SELECT image_url FROM product_images WHERE product_id = p.id AND is_primary = true LIMIT 1) as image_url
    FROM products p
    LEFT JOIN categories c ON p.category_id = c.id
    WHERE p.is_published = true AND p.quantity > 0
  `;
  const params = [];
  if (category) {
    query += ` AND p.category_id = $1`;
    params.push(category);
  }
  if (search) {
    query += ` AND (p.name ILIKE $${params.length + 1} OR p.description ILIKE $${params.length + 1})`;
    params.push(`%${search}%`);
  }
  query += ` ORDER BY p.created_at DESC`;
  
  const result = await pool.query(query, params);
  res.json({ success: true, data: result.rows });
});

app.get('/api/products/:id', async (req, res) => {
  const result = await pool.query(`
    SELECT p.*, c.name as category_name,
      (SELECT json_agg(image_url) FROM product_images WHERE product_id = p.id) as images
    FROM products p
    LEFT JOIN categories c ON p.category_id = c.id
    WHERE p.id = $1
  `, [req.params.id]);
  res.json({ success: true, data: result.rows[0] });
});

// ==================== PRODUCTS (Owner) ====================
app.get('/api/owner/products', authenticate, async (req, res) => {
  const result = await pool.query('SELECT * FROM products ORDER BY created_at DESC');
  res.json({ success: true, data: result.rows });
});

app.post('/api/owner/products', authenticate, upload.array('images', 5), async (req, res) => {
  const { name, description, category_id, price, discount_price, quantity, sku, brand, is_published, is_featured } = req.body;
  const slug = name.toLowerCase().replace(/[^a-z0-9]+/g, '-');
  const productId = uuidv4();
  const images = req.files ? req.files.map(f => `/uploads/${f.filename}`) : [];
  
  await pool.query(`
    INSERT INTO products (id, name, slug, description, category_id, price, discount_price, quantity, sku, brand, is_published, is_featured, images)
    VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13)
  `, [productId, name, slug, description, category_id, price, discount_price, quantity, sku, brand, is_published === 'true', is_featured === 'true', images]);
  
  res.json({ success: true, data: { id: productId } });
});

app.put('/api/owner/products/:id', authenticate, async (req, res) => {
  const { name, description, category_id, price, discount_price, quantity, sku, brand, is_published, is_featured } = req.body;
  await pool.query(`
    UPDATE products SET 
      name=$1, description=$2, category_id=$3, price=$4, discount_price=$5, quantity=$6, sku=$7, brand=$8, 
      is_published=$9, is_featured=$10, updated_at=CURRENT_TIMESTAMP
    WHERE id=$11
  `, [name, description, category_id, price, discount_price, quantity, sku, brand, is_published === 'true', is_featured === 'true', req.params.id]);
  res.json({ success: true });
});

app.delete('/api/owner/products/:id', authenticate, async (req, res) => {
  await pool.query('DELETE FROM products WHERE id = $1', [req.params.id]);
  res.json({ success: true });
});

// ==================== CATEGORIES ====================
app.get('/api/categories', async (req, res) => {
  const result = await pool.query('SELECT * FROM categories WHERE is_active = true ORDER BY name');
  res.json({ success: true, data: result.rows });
});

// ==================== CART ====================
app.get('/api/cart', authenticate, async (req, res) => {
  let cart = await pool.query('SELECT id FROM cart WHERE user_id = $1', [req.user.id]);
  if (cart.rows.length === 0) {
    cart = await pool.query('INSERT INTO cart (id, user_id) VALUES ($1, $2) RETURNING id', [uuidv4(), req.user.id]);
  }
  
  const items = await pool.query(`
    SELECT ci.*, p.name, p.price, p.discount_price,
      (SELECT image_url FROM product_images WHERE product_id = p.id AND is_primary = true LIMIT 1) as image_url
    FROM cart_items ci
    JOIN products p ON ci.product_id = p.id
    WHERE ci.cart_id = $1
  `, [cart.rows[0].id]);
  
  res.json({ success: true, data: { cart_id: cart.rows[0].id, items: items.rows } });
});

app.post('/api/cart/items', authenticate, async (req, res) => {
  const { product_id, quantity } = req.body;
  let cart = await pool.query('SELECT id FROM cart WHERE user_id = $1', [req.user.id]);
  if (cart.rows.length === 0) {
    cart = await pool.query('INSERT INTO cart (id, user_id) VALUES ($1, $2) RETURNING id', [uuidv4(), req.user.id]);
  }
  
  const product = await pool.query('SELECT price FROM products WHERE id = $1', [product_id]);
  await pool.query(
    'INSERT INTO cart_items (id, cart_id, product_id, quantity, price_at_time) VALUES ($1, $2, $3, $4, $5)',
    [uuidv4(), cart.rows[0].id, product_id, quantity, product.rows[0].price]
  );
  res.json({ success: true });
});

app.delete('/api/cart/items/:item_id', authenticate, async (req, res) => {
  await pool.query('DELETE FROM cart_items WHERE id = $1', [req.params.item_id]);
  res.json({ success: true });
});

app.put('/api/cart/items/:item_id', authenticate, async (req, res) => {
  const { quantity } = req.body;
  await pool.query('UPDATE cart_items SET quantity = $1 WHERE id = $2', [quantity, req.params.item_id]);
  res.json({ success: true });
});

// ==================== ORDERS ====================
app.post('/api/orders', authenticate, async (req, res) => {
  const { cart_id, delivery_method, delivery_address, notes } = req.body;
  
  const items = await pool.query(`
    SELECT ci.*, p.name, p.price
    FROM cart_items ci
    JOIN products p ON ci.product_id = p.id
    WHERE ci.cart_id = $1
  `, [cart_id]);
  
  if (items.rows.length === 0) return res.status(400).json({ success: false, error: 'Cart is empty' });
  
  const subtotal = items.rows.reduce((sum, i) => sum + (i.price_at_time * i.quantity), 0);
  const delivery_fee = delivery_method === 'delivery' ? 50 : 0;
  const total = subtotal + delivery_fee;
  const orderId = uuidv4();
  const orderNumber = `ORD-${Date.now()}`;
  
  await pool.query(`
    INSERT INTO orders (id, order_number, user_id, subtotal, delivery_fee, total_amount, delivery_method, delivery_address, notes)
    VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
  `, [orderId, orderNumber, req.user.id, subtotal, delivery_fee, total, delivery_method, delivery_address, notes]);
  
  for (const item of items.rows) {
    await pool.query(
      'INSERT INTO order_items (id, order_id, product_id, product_name, quantity, price_at_time, total_price) VALUES ($1, $2, $3, $4, $5, $6, $7)',
      [uuidv4(), orderId, item.product_id, item.name, item.quantity, item.price_at_time, item.price_at_time * item.quantity]
    );
    await pool.query('UPDATE products SET quantity = quantity - $1, sold_count = sold_count + $1 WHERE id = $2', [item.quantity, item.product_id]);
  }
  
  await pool.query('DELETE FROM cart_items WHERE cart_id = $1', [cart_id]);
  
  // Notify owner
  const owner = await pool.query('SELECT id FROM users WHERE role = $1', ['owner']);
  if (owner.rows.length > 0) {
    await pool.query(
      'INSERT INTO notifications (id, user_id, type, title, message, data) VALUES ($1, $2, $3, $4, $5, $6)',
      [uuidv4(), owner.rows[0].id, 'order', 'New Order', `Order #${orderNumber} has been placed`, JSON.stringify({ order_id: orderId })]
    );
  }
  
  res.json({ success: true, data: { order_id: orderId, order_number: orderNumber } });
});

app.get('/api/orders', authenticate, async (req, res) => {
  const result = await pool.query(`
    SELECT o.*, json_agg(json_build_object('id', oi.id, 'product_name', oi.product_name, 'quantity', oi.quantity, 'price', oi.price_at_time)) as items
    FROM orders o
    LEFT JOIN order_items oi ON oi.order_id = o.id
    WHERE o.user_id = $1
    GROUP BY o.id
    ORDER BY o.created_at DESC
  `, [req.user.id]);
  res.json({ success: true, data: result.rows });
});

// ==================== OWNER ORDERS ====================
app.get('/api/owner/orders', authenticate, async (req, res) => {
  const result = await pool.query(`
    SELECT o.*, u.first_name, u.last_name, u.email, u.phone_number, u.address,
      json_agg(json_build_object('id', oi.id, 'product_name', oi.product_name, 'quantity', oi.quantity, 'price', oi.price_at_time)) as items
    FROM orders o
    JOIN users u ON o.user_id = u.id
    LEFT JOIN order_items oi ON oi.order_id = o.id
    GROUP BY o.id, u.first_name, u.last_name, u.email, u.phone_number, u.address
    ORDER BY o.created_at DESC
  `);
  res.json({ success: true, data: result.rows });
});

app.patch('/api/owner/orders/:id/status', authenticate, async (req, res) => {
  const { status } = req.body;
  await pool.query('UPDATE orders SET status = $1, updated_at = CURRENT_TIMESTAMP WHERE id = $2', [status, req.params.id]);
  
  // Get order details for notification
  const order = await pool.query('SELECT user_id, order_number FROM orders WHERE id = $1', [req.params.id]);
  if (order.rows.length > 0) {
    await pool.query(
      'INSERT INTO notifications (id, user_id, type, title, message, data) VALUES ($1, $2, $3, $4, $5, $6)',
      [uuidv4(), order.rows[0].user_id, 'order_status', 'Order Status Updated', `Your order #${order.rows[0].order_number} is now ${status}`, JSON.stringify({ order_id: req.params.id, status })]
    );
  }
  
  res.json({ success: true });
});

// ==================== CUSTOMERS ====================
app.get('/api/owner/customers', authenticate, async (req, res) => {
  const result = await pool.query(`
    SELECT u.id, u.email, u.first_name, u.last_name, u.phone_number, u.address,
      COUNT(o.id) as total_orders,
      COALESCE(SUM(o.total_amount), 0) as total_spent
    FROM users u
    LEFT JOIN orders o ON o.user_id = u.id
    WHERE u.role = 'customer'
    GROUP BY u.id
    ORDER BY u.created_at DESC
  `);
  res.json({ success: true, data: result.rows });
});

app.delete('/api/owner/customers/:id', authenticate, async (req, res) => {
  await pool.query('UPDATE users SET is_active = false WHERE id = $1', [req.params.id]);
  res.json({ success: true });
});

// ==================== MESSAGES ====================
app.get('/api/messages/:userId', authenticate, async (req, res) => {
  const result = await pool.query(`
    SELECT m.*, u.first_name, u.last_name
    FROM messages m
    JOIN users u ON m.sender_id = u.id
    WHERE (m.sender_id = $1 AND m.receiver_id = $2) OR (m.sender_id = $2 AND m.receiver_id = $1)
    ORDER BY m.created_at ASC
  `, [req.user.id, req.params.userId]);
  res.json({ success: true, data: result.rows });
});

app.get('/api/conversations', authenticate, async (req, res) => {
  const result = await pool.query(`
    SELECT DISTINCT 
      CASE 
        WHEN m.sender_id = $1 THEN m.receiver_id
        ELSE m.sender_id
      END as other_user_id,
      u.first_name, u.last_name, u.avatar_url,
      (SELECT message FROM messages WHERE (sender_id = $1 AND receiver_id = u.id) OR (sender_id = u.id AND receiver_id = $1) ORDER BY created_at DESC LIMIT 1) as last_message
    FROM messages m
    JOIN users u ON u.id = CASE WHEN m.sender_id = $1 THEN m.receiver_id ELSE m.sender_id END
    WHERE m.sender_id = $1 OR m.receiver_id = $1
    ORDER BY m.created_at DESC
  `, [req.user.id]);
  res.json({ success: true, data: result.rows });
});

// ==================== NOTIFICATIONS ====================
app.get('/api/notifications', authenticate, async (req, res) => {
  const result = await pool.query(
    'SELECT * FROM notifications WHERE user_id = $1 ORDER BY created_at DESC LIMIT 50',
    [req.user.id]
  );
  res.json({ success: true, data: result.rows });
});

app.patch('/api/notifications/:id/read', authenticate, async (req, res) => {
  await pool.query('UPDATE notifications SET is_read = true WHERE id = $1', [req.params.id]);
  res.json({ success: true });
});

// ==================== ANALYTICS ====================
app.get('/api/owner/analytics', authenticate, async (req, res) => {
  const stats = await pool.query(`
    SELECT 
      (SELECT COUNT(*) FROM products) as total_products,
      (SELECT COUNT(*) FROM orders) as total_orders,
      (SELECT COALESCE(SUM(total_amount), 0) FROM orders WHERE status = 'delivered') as total_revenue,
      (SELECT COUNT(*) FROM orders WHERE status = 'pending') as pending_orders,
      (SELECT COUNT(*) FROM products WHERE quantity < 10 AND is_published = true) as low_stock,
      (SELECT COUNT(*) FROM users WHERE role = 'customer') as total_customers
  `);
  res.json({ success: true, data: { stats: stats.rows[0] } });
});

app.get('/health', (req, res) => {
  res.json({ status: 'healthy' });
});

server.listen(PORT, '0.0.0.0', () => {
  console.log(`\n✅ Server running on http://localhost:${PORT}`);
  console.log(`🔌 Socket.io ready for real-time chat`);
  console.log(`👤 Owner: owner@sarishop.com / owner123`);
  console.log(`👤 Customer: customer@example.com / customer123\n`);
});
