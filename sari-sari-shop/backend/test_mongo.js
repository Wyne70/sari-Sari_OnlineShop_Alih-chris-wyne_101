const mongoose = require('mongoose');

const MONGODB_URI = 'mongodb+srv://erwyne_db_user:erwynepogidb123@cluster0.rdcdivz.mongodb.net/sari_sari_db?retryWrites=true&w=majority&appName=Cluster0';

console.log('Testing MongoDB connection...');

mongoose.connect(MONGODB_URI)
.then(() => {
  console.log('✅ MongoDB connected successfully!');
  console.log('Database:', mongoose.connection.db.databaseName);
  process.exit(0);
})
.catch(err => {
  console.error('❌ MongoDB connection failed:', err.message);
  process.exit(1);
});
