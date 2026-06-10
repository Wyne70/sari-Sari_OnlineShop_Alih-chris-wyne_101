// lib/services/image_picker_service.dart
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cross_file/cross_file.dart';


class ImagePickerService {
  static final ImagePicker _picker = ImagePicker();

  static Future? get pickImage => null;
  
  // Pick image from gallery (works on all platforms)
  static Future<XFile?> pickImageFromGallery() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );
      return image;
    } catch (e) {
      print('Error picking image from gallery: $e');
      return null;
    }
  }
  
  // Pick image from camera (works on all platforms)
  static Future<XFile?> pickImageFromCamera() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
      );
      return image;
    } catch (e) {
      print('Error taking photo: $e');
      return null;
    }
  }
  
  // Get image widget for product display
  static Widget buildProductImage(String? imageUrl, {double height = 140, double width = double.infinity}) {
    if (imageUrl != null && imageUrl.isNotEmpty) {
      if (imageUrl.startsWith('http')) {
        return Image.network(
          imageUrl,
          height: height,
          width: width,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _buildPlaceholder(),
        );
      }
    }
    return _buildPlaceholder();
  }
  
  static Widget _buildPlaceholder() {
    return Container(
      color: Colors.grey.shade200,
      child: const Center(
        child: Icon(Icons.image, size: 50, color: Colors.grey),
      ),
    );
  }
  
  // Delete image (web version does nothing)
  static Future<void> deleteImage(String imagePath) async {
    // On web, we don't delete files
    print('Delete image: $imagePath (web: no action)');
  }
}