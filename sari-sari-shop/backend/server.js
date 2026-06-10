const express = require('express');
const cors = require('cors');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const mongoose = require('mongoose');

const app = express();
const PORT = 3001;

app.use(cors());
app.use(express.json());

// MongoDB Connection String
const MONGODB_URI = 'mongodb+srv://erwyne_db_user:erwynepogidb123@cluster0.rdcdivz.mongodb.net/sari_sari_db?retryWrites=true&w=majority&appName=Cluster0';

console.log('🔌 Connecting to MongoDB Atlas...');

let User;
let isConnected = false;

mongoose.connect(MONGODB_URI)
  .then(() => {
    isConnected = true;
    console.log('✅ MongoDB Atlas connected successfully!');
    
    const userSchema = new mongoose.Schema({
      id: { type: String, required: true, unique: true },
      email: { type: String, required: true, unique: true },
      password_hash: { type: String, required: true },
      full_name: { type: String, required: true },
      phone_number: String,
      role: { type: String, default: 'customer' },
      created_at: { type: Date, default: Date.now }
    });
    
    User = mongoose.model('User', userSchema);
    console.log('✅ User model ready');
  })
  .catch(err => {
    console.error('❌ MongoDB connection error:', err.message);
  });

// Health check
app.get('/health', (req, res) => {
  res.json({ 
    status: 'ok', 
    mongodb: isConnected ? 'connected' : 'disconnected',
    timestamp: new Date().toISOString()
  });
});

// REGISTER - This is what your Flutter app calls
app.post('/api/register', async (req, res) => {
  console.log('📝 RECEIVED REGISTRATION:', req.body.email);
  
  if (!isConnected) {
    return res.status(503).json({ 
      success: false, 
      error: 'MongoDB not connected. Please try again.' 
    });
  }
  
  try {
    const { email, password, full_name, phone_number, role } = req.body;
    
    // Check if user exists
    const existingUser = await User.findOne({ email });
    if (existingUser) {
      console.log('❌ User already exists:', email);
      return res.status(409).json({ 
        success: false, 
        error: 'User already exists' 
      });
    }
    
    // Hash password
    const password_hash = await bcrypt.hash(password, 10);
    const id = Date.now().toString();
    
    // Create user
    const newUser = new User({
      id,
      email,
      password_hash,
      full_name,
      phone_number: phone_number || '',
      role: role || 'customer',
      created_at: new Date()
    });
    
    await newUser.save();
    console.log('✅ USER SAVED TO MONGODB:', email);
    
    // Create token
    const token = jwt.sign(
      { id, email, role: role || 'customer' },
      'secret_key',
      { expiresIn: '7d' }
    );
    
    res.json({
      success: true,
      message: 'Registration successful',
      token,
      user: {
        id,
        email,
        full_name,
        role: role || 'customer',
        phone_number: phone_number || ''
      }
    });
    
  } catch (error) {
    console.error('❌ Register error:', error);
    res.status(500).json({ success: false, error: error.message });
  }
});

// Login
app.post('/api/login', async (req, res) => {
  console.log('🔐 LOGIN:', req.body.email);
  
  if (!isConnected) {
    return res.status(503).json({ success: false, error: 'MongoDB not connected' });
  }
  
  try {
    const { email, password } = req.body;
    
    const user = await User.findOne({ email });
    if (!user) {
      return res.status(401).json({ success: false, error: 'Invalid credentials' });
    }
    
    const valid = await bcrypt.compare(password, user.password_hash);
    if (!valid) {
      return res.status(401).json({ success: false, error: 'Invalid credentials' });
    }
    
    const token = jwt.sign(
      { id: user.id, email: user.email, role: user.role },
      'secret_key',
      { expiresIn: '7d' }
    );
    
    console.log('✅ LOGIN SUCCESS:', email);
    
    res.json({
      success: true,
      token,
      user: {
        id: user.id,
        email: user.email,
        full_name: user.full_name,
        role: user.role,
        phone_number: user.phone_number
      }
    });
    
  } catch (error) {
    console.error('Login error:', error);
    res.status(500).json({ success: false, error: error.message });
  }
});

// Get all users (for testing)
app.get('/api/users', async (req, res) => {
  if (!isConnected) {
    return res.json({ success: true, data: [] });
  }
  
  const users = await User.find().select('-password_hash');
  res.json({ success: true, data: users });
});

app.listen(PORT, () => {
  console.log(`\n🚀 BACKEND RUNNING on http://localhost:${PORT}`);
  console.log(`📡 MongoDB: ${isConnected ? 'CONNECTED ✅' : 'DISCONNECTED ❌'}\n`);
});
