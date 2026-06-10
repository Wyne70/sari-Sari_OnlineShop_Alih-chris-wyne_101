const express = require('express');
const cors = require('cors');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const { v4: uuidv4 } = require('uuid');
const multer = require('multer');
const path = require('path');
const fs = require('fs');

const app = express();
const PORT = 3000;

// Create uploads directory
const uploadDir = path.join(__dirname, 'uploads');
if (!fs.existsSync(uploadDir)) fs.mkdirSync(uploadDir, { recursive: true });
app.use('/uploads', express.static(uploadDir));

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

// In-memory storage
let users = [];
let products = [];
let categories = [
  { id: '1', name: 'Snacks' },
  { id: '2', name: 'Beverages' },
  { id: '3', name: 'Rice & Noodles' },
  { id: '4', name: 'Canned Goods' },
  { id: '5', name: 'Household' },
];

// Create default owner
const defaultHash = bcrypt.hashSync('owner123', 10);
users.push({
  id: uuidv4(),
  email: 'owner@sarishop.com',
  password_hash: defaultHash,
  first_name: 'Store',
  last_name: 'Owner',
  role: 'owner',
});

// Sample products
products = [
  { id: uuidv4(), name: 'Instant Noodles', price: 15, quantity: 100, category_id: '1', description: 'Delicious noodles', status: 'active', is_published: true, images: [], created_at: new Date().toISOString() },
  { id: uuidv4(), name: 'Canned Sardines', price: 25, quantity: 50, category_id: '4', description: 'Premium sardines', status: 'active', is_published: true, images: [], created_at: new Date().toISOString() },
  { id: uuidv4(), name: 'Rice 5kg', price: 250, quantity: 30, category_id: '3', description: 'Premium rice', status: 'active', is_published: true, images: [], created_at: new Date().toISOString() },
];

// ==================== AUTH ====================
app.post('/api/auth/register', async (req, res) => {
  const { email, password, first_name, last_name, role } = req.body;
  if (users.find(u => u.email === email)) {
    return res.status(400).json({ success: false, error: 'Email exists' });
  }
  const hash = await bcrypt.hash(password, 10);
  const userId = uuidv4();
  users.push({ id: userId, email, password_hash: hash, first_name, last_name, role: role || 'customer' });
  const token = jwt.sign({ userId, email, role: role || 'customer' }, 'secret123', { expiresIn: '7d' });
  res.json({ success: true, data: { user: { id: userId, email, first_name, last_name, role: role || 'customer' }, token } });
});

app.post('/api/auth/login', async (req, res) => {
  const { email, password } = req.body;
  const user = users.find(u => u.email === email);
  if (!user) return res.status(401).json({ success: false, error: 'Invalid credentials' });
  const valid = await bcrypt.compare(password, user.password_hash);
  if (!valid) return res.status(401).json({ success: false, error: 'Invalid credentials' });
  const token = jwt.sign({ userId: user.id, email: user.email, role: user.role }, 'secret123', { expiresIn: '7d' });
  res.json({ success: true, data: { user: { id: user.id, email, first_name: user.first_name, last_name: user.last_name, role: user.role }, token } });
});

app.get('/api/auth/me', (req, res) => {
  const token = req.headers.authorization?.split(' ')[1];
  if (!token) return res.status(401).json({ success: false });
  try {
    const decoded = jwt.verify(token, 'secret123');
    const user = users.find(u => u.id === decoded.userId);
    res.json({ success: true, data: user });
  } catch {
    res.status(401).json({ success: false });
  }
});

// ==================== CATEGORIES ====================
app.get('/api/categories', (req, res) => {
  res.json({ success: true, data: categories });
});

// ==================== PRODUCTS ====================
app.get('/api/products', (req, res) => {
  res.json({ success: true, data: products });
});

app.get('/api/products/:id', (req, res) => {
  const product = products.find(p => p.id === req.params.id);
  res.json({ success: true, data: product });
});

app.post('/api/products', (req, res) => {
  const { name, description, category_id, price, quantity, is_published, images } = req.body;
  const newProduct = {
    id: uuidv4(),
    name,
    description: description || '',
    category_id,
    price: parseFloat(price),
    quantity: parseInt(quantity),
    status: 'active',
    is_published: is_published || false,
    images: images || [],
    created_at: new Date().toISOString()
  };
  products.push(newProduct);
  res.json({ success: true, data: newProduct });
});

app.put('/api/products/:id', (req, res) => {
  const index = products.findIndex(p => p.id === req.params.id);
  if (index !== -1) {
    products[index] = { ...products[index], ...req.body, updated_at: new Date().toISOString() };
  }
  res.json({ success: true });
});

app.delete('/api/products/:id', (req, res) => {
  products = products.filter(p => p.id !== req.params.id);
  res.json({ success: true });
});

// ==================== IMAGE UPLOAD ====================
app.post('/api/products/upload', upload.array('images', 10), (req, res) => {
  if (!req.files || req.files.length === 0) {
    return res.status(400).json({ success: false, error: 'No files uploaded' });
  }
  const uploadedImages = req.files.map(file => ({ url: `/uploads/${file.filename}`, filename: file.filename }));
  res.json({ success: true, data: uploadedImages });
});

// ==================== ORDERS ====================
app.get('/api/orders', (req, res) => {
  res.json({ success: true, data: [] });
});

app.patch('/api/orders/:id/status', (req, res) => {
  res.json({ success: true });
});

// ==================== ANALYTICS ====================
app.get('/api/analytics/dashboard', (req, res) => {
  res.json({
    success: true,
    data: {
      stats: {
        total_products: products.length,
        total_orders: 0,
        total_revenue: 0,
        pending_orders: 0,
        low_stock: products.filter(p => p.quantity < 10).length,
        total_customers: users.filter(u => u.role === 'customer').length
      },
      daily_sales: [],
      top_products: []
    }
  });
});

// ==================== CUSTOMERS ====================
app.get('/api/customers', (req, res) => {
  const customers = users.filter(u => u.role === 'customer').map(u => ({
    id: u.id,
    name: `${u.first_name} ${u.last_name}`,
    email: u.email,
    orders: 0,
    spent: 0
  }));
  res.json({ success: true, data: customers });
});

// ==================== HEALTH ====================
app.get('/health', (req, res) => {
  res.json({ status: 'healthy' });
});

app.listen(PORT, '0.0.0.0', () => {
  console.log('\n✅ Server running on http://localhost:3000');
  console.log('👤 Owner: owner@sarishop.com / owner123\n');
});
