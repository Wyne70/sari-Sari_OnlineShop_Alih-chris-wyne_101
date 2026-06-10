const express = require('express');
const cors = require('cors');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const fs = require('fs');
const { v4: uuidv4 } = require('uuid');
const multer = require('multer');

const app = express();
const PORT = 3000;

// Configure multer for local file storage
const storage = multer.diskStorage({
  destination: (req, file, cb) => {
    const dir = './uploads';
    if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });
    cb(null, dir);
  },
  filename: (req, file, cb) => {
    const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1E9);
    cb(null, uniqueSuffix + '-' + file.originalname);
  }
});

const upload = multer({ 
  storage,
  limits: { fileSize: 10 * 1024 * 1024 },
  fileFilter: (req, file, cb) => {
    const allowedTypes = /jpeg|jpg|png|gif|webp/;
    const extname = allowedTypes.test(file.originalname.toLowerCase());
    const mimetype = allowedTypes.test(file.mimetype);
    if (mimetype && extname) {
      cb(null, true);
    } else {
      cb(new Error('Only images are allowed'));
    }
  }
});

app.use(cors({ origin: '*' }));
app.use(express.json());
app.use('/uploads', express.static('uploads'));

// File-based storage
let users = [];
let products = [];
const DATA_FILE = 'data.json';

if (fs.existsSync(DATA_FILE)) {
  try {
    const data = JSON.parse(fs.readFileSync(DATA_FILE, 'utf8'));
    users = data.users || [];
    products = data.products || [];
    console.log(`📂 Loaded ${users.length} users, ${products.length} products`);
  } catch(e) {}
}

function saveData() {
  fs.writeFileSync(DATA_FILE, JSON.stringify({ users, products }, null, 2));
}

// Image Upload
app.post('/api/v1/upload', upload.single('image'), (req, res) => {
  console.log('📸 Uploading image...');
  
  if (!req.file) {
    return res.status(400).json({ success: false, error: 'No file uploaded' });
  }

  const imageUrl = `/uploads/${req.file.filename}`;
  console.log('✅ Image saved:', imageUrl);
  
  res.json({
    success: true,
    data: {
      url: imageUrl,
      filename: req.file.filename,
      size: req.file.size
    }
  });
});

// Auth endpoints
app.post('/api/v1/auth/register', async (req, res) => {
  const { email, password, first_name, last_name, role } = req.body;
  
  if (users.find(u => u.email === email)) {
    return res.status(400).json({ success: false, error: 'Email exists' });
  }
  
  const hash = await bcrypt.hash(password, 10);
  const userId = uuidv4();
  const newUser = {
    id: userId, email, password_hash: hash, first_name, last_name,
    role: role || 'buyer', created_at: new Date().toISOString()
  };
  users.push(newUser);
  saveData();
  
  const token = jwt.sign({ userId, email, role: newUser.role }, 'secret123', { expiresIn: '7d' });
  res.json({ success: true, data: { user: { id: userId, email, first_name, last_name, role: newUser.role }, token } });
});

app.post('/api/v1/auth/login', async (req, res) => {
  const { email, password } = req.body;
  const user = users.find(u => u.email === email);
  
  if (!user) return res.status(401).json({ success: false, error: 'Invalid credentials' });
  
  const valid = await bcrypt.compare(password, user.password_hash);
  if (!valid) return res.status(401).json({ success: false, error: 'Invalid credentials' });
  
  const token = jwt.sign({ userId: user.id, email: user.email, role: user.role }, 'secret123', { expiresIn: '7d' });
  res.json({ success: true, data: { user: { id: user.id, email, first_name: user.first_name, last_name: user.last_name, role: user.role }, token } });
});

app.get('/api/v1/auth/me', (req, res) => {
  const token = req.headers.authorization?.split(' ')[1];
  if (!token) return res.status(401).json({ success: false });
  try {
    const decoded = jwt.verify(token, 'secret123');
    const user = users.find(u => u.id === decoded.userId);
    res.json({ success: true, data: user });
  } catch { res.status(401).json({ success: false }); }
});

// Products
app.get('/api/v1/products', (req, res) => {
  res.json({ success: true, data: products });
});

app.post('/api/v1/products', (req, res) => {
  const token = req.headers.authorization?.split(' ')[1];
  if (!token) return res.status(401).json({ success: false });
  
  const { name, price, quantity, category, description, images } = req.body;
  const newProduct = {
    id: uuidv4(), 
    name, 
    price: parseFloat(price), 
    quantity: parseInt(quantity),
    category: category || 'Uncategorized', 
    description: description || '', 
    images: images || [],
    created_at: new Date().toISOString()
  };
  products.push(newProduct);
  saveData();
  res.json({ success: true, data: newProduct });
});

app.delete('/api/v1/products/:id', (req, res) => {
  products = products.filter(p => p.id !== req.params.id);
  saveData();
  res.json({ success: true });
});

// Orders
app.get('/api/v1/orders', (req, res) => {
  res.json({ success: true, data: [] });
});

app.patch('/api/v1/orders/:id/status', (req, res) => {
  res.json({ success: true });
});

// Stores
app.get('/api/v1/stores', (req, res) => {
  res.json({ success: true, data: [] });
});

// Health check
app.get('/health', (req, res) => {
  res.json({ status: 'healthy', timestamp: new Date().toISOString() });
});

// Start server
app.listen(PORT, '0.0.0.0', () => {
  console.log('\n' + '='.repeat(50));
  console.log('🛍️  SARI-SARI SHOP API');
  console.log('='.repeat(50));
  console.log(`✅ Server: http://0.0.0.0:${PORT}`);
  console.log(`📱 Access from phone: http://10.0.19.206:${PORT}`);
  console.log(`📁 Uploads: http://10.0.19.206:${PORT}/uploads`);
  console.log('='.repeat(50) + '\n');
});
