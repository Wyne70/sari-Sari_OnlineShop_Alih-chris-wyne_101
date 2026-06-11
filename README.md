# 🏪 SariSari Online Shop

[![Flutter](https://img.shields.io/badge/Flutter-3.0+-blue.svg)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.0+-blue.svg)](https://dart.dev)
[![Node.js](https://img.shields.io/badge/Node.js-18.x-green.svg)](https://nodejs.org)
[![MongoDB](https://img.shields.io/badge/MongoDB-Atlas-green.svg)](https://mongodb.com)
[![License](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

A complete Flutter e-commerce application for community sari-sari stores with **offline-first capability** and **real-time cloud synchronization**.

## 📱 About the App

SariSari Online Shop is a modern digital solution for traditional neighborhood stores. It allows store owners to manage their inventory online while enabling customers to browse products, place orders, and communicate with store owners - all with seamless offline support.

## ✨ Features

### 👤 Customer Features
- **Product Browsing** - Browse products with search, filter by category, and sort by price/newest
- **Wishlist** - Save favorite products for later purchase
- **Shopping Cart** - Add/remove items, update quantities, view total
- **Order Management** - Place orders, track status, view order history
- **Offline Support** - Continue shopping even without internet connection
- **Real-time Chat** - Message store owners directly
- **Product Reviews** - Rate and review purchased products
- **Payment Methods** - COD, GCash, Bank Transfer

### 👑 Owner Features
- **Shop Setup** - Create and customize store profile with logo and banner
- **Product Management** - Add, edit, delete, and restore products
- **Inventory Tracking** - Monitor stock levels with low stock alerts
- **Order Processing** - Accept, prepare, pack, and deliver orders
- **Order Status Flow** - Pending → Accepted → Preparing → Packed → Out for Delivery → Delivered → Completed
- **Customer Management** - View and manage customer list
- **Analytics Dashboard** - Sales reports, revenue tracking, product performance
- **Customer Communication** - Real-time chat with customers
- **Notifications** - Receive instant notifications for new orders

## 🛠️ Tech Stack

| Layer | Technology |
|-------|------------|
| **Frontend** | Flutter (Dart) |
| **Backend** | Node.js + Express |
| **Local Database** | SQLite (offline-first) |
| **Cloud Database** | MongoDB Atlas |
| **Authentication** | JWT (JSON Web Tokens) |
| **State Management** | Provider |
| **Image Picker** | image_picker |
| **HTTP Client** | http package |

## 📐 System Architecture


## 📱 App Screenshots

### Customer Dashboard
| Home | Cart | Orders |
|------|------|--------|
| Product browsing with search/filter | Add/remove items, update quantity | Track order status |

### Owner Dashboard
| Dashboard | Products | Orders |
|-----------|----------|--------|
| Sales analytics and stats | Add/edit/delete products | Process orders with status updates |

## 🚀 Installation

### Prerequisites
- Flutter SDK (3.0+)
- Node.js (18.x+)
- MongoDB Atlas account
- Git

### Backend Setup

# Clone the repository
git clone https://github.com/Wyne70/sari-Sari_OnlineShop_Alih-chris-wyne-101.git
cd sari-Sari_OnlineShop_Alih-chris-wyne-101/sari_sari_backend

# Install dependencies
npm install

# Create .env file
echo "MONGODB_URI=your_mongodb_connection_string" > .env
echo "JWT_SECRET=your_jwt_secret" >> .env
echo "PORT=3001" >> .env

# Start the backend server
node server.js



# Navigate to frontend directory
cd ../sari_sari-shop/frontend/sari_sari_app

# Get Flutter dependencies
flutter pub get

# Create .env file
echo "MONGODB_API_URL=http://localhost:3001/api" > .env

# Run the app
flutter run
