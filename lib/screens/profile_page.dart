import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class ProfilePage extends StatefulWidget {
  final String email;

  const ProfilePage({super.key, required this.email});

  @override
  ProfilePageState createState() => ProfilePageState();
}

class ProfilePageState extends State<ProfilePage> {
  File? _image;
  String? _downloadUrl;
  final ImagePicker _picker = ImagePicker();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _emailController.text = widget.email;
    _loadProfileData();
  }

  /// 🔹 Pick & Upload Image
  Future<void> _pickAndUploadImage() async {
    try {
      final pickedFile = await _picker.pickImage(source: ImageSource.gallery);

      if (pickedFile != null) {
        File? croppedImage = await _cropImage(File(pickedFile.path));

        if (croppedImage != null) {
          setState(() {
            _image = croppedImage;
          });

          // Upload to Cloudinary
          String? imageUrl = await _uploadImageToCloudinary(_image!);
          if (imageUrl != null) {
            _downloadUrl = imageUrl;

            final user = FirebaseAuth.instance.currentUser;
            if (user == null) throw Exception("No authenticated user.");

            // Save URL to Firestore
            await _firestore.collection('users').doc(user.uid).update({
              'image_url': _downloadUrl,
            });

            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Image uploaded successfully!')),
            );
            setState(() {});
          }
        }
      }
    } catch (e) {
      debugPrint("❌ Error uploading image: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error uploading image: $e')),
      );
    }
  }

  /// 🔹 Improved Cropper UI for Accuracy
  Future<File?> _cropImage(File imageFile) async {
  CroppedFile? croppedFile = await ImageCropper().cropImage(
    sourcePath: imageFile.path,
    aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1), // Keeps square crop
    uiSettings: [
      AndroidUiSettings(
        toolbarTitle: '', // ✅ Forces additional padding to push toolbar lower
        toolbarColor: Colors.blue,
        toolbarWidgetColor: Colors.white,
        hideBottomControls: false, // ✅ Keeps bottom UI intact
        showCropGrid: true, // ✅ Ensures grid visibility
        statusBarColor: Colors.black, // ✅ Prevents blending with the status bar
        backgroundColor: Colors.black, // ✅ Ensures proper contrast
      ),
      IOSUiSettings(
        title: 'Crop Image',
        hidesNavigationBar: false, // ✅ Ensures navigation bar is visible
        aspectRatioLockEnabled: true, // ✅ Keeps aspect ratio locked
      ),
    ],
  );

  return croppedFile != null ? File(croppedFile.path) : null;
}


  /// 🔹 Upload Image to Cloudinary
  Future<String?> _uploadImageToCloudinary(File imageFile) async {
    const String cloudName = "dxtqfa5xr";
    const String uploadPreset = "versabot";

    final String uploadUrl = "https://api.cloudinary.com/v1_1/$cloudName/image/upload";

    try {
      var request = http.MultipartRequest('POST', Uri.parse(uploadUrl));
      request.fields['upload_preset'] = uploadPreset;
      request.files.add(await http.MultipartFile.fromPath('file', imageFile.path));

      var response = await request.send();
      var responseData = await http.Response.fromStream(response);

      if (response.statusCode == 200) {
        final jsonResponse = jsonDecode(responseData.body);
        return jsonResponse["secure_url"];
      } else {
        return null;
      }
    } catch (e) {
      return null;
    }
  }

  /// 🔹 Load Profile Data
  Future<void> _loadProfileData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception("No authenticated user.");

      final DocumentSnapshot snapshot = await _firestore.collection('users').doc(user.uid).get();
      if (snapshot.exists) {
        final data = snapshot.data() as Map<String, dynamic>;

        _nameController.text = data['name'] ?? '';
        _phoneController.text = data['phone'] ?? '';
        _emailController.text = data['email'] ?? '';
        _addressController.text = data['address'] ?? '';
        _downloadUrl = data['image_url'];

        setState(() {});
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error loading profile: $e')));
    }
  }

  /// 🔹 Update Profile Information
  Future<void> _updateProfile() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception("No authenticated user.");

      await _firestore.collection('users').doc(user.uid).update({
        'name': _nameController.text,
        'phone': _phoneController.text,
        'address': _addressController.text,
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully!')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error updating profile: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0E5EC),
      appBar: AppBar(
        backgroundColor: Colors.blue[800],
        title: const Text("Profile", style: TextStyle(color: Colors.white)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            GestureDetector(
              onTap: _pickAndUploadImage,
              child: CircleAvatar(
                radius: 60,
                backgroundColor: Colors.transparent,
                backgroundImage: _downloadUrl != null ? NetworkImage(_downloadUrl!) : null,
                child: _downloadUrl == null ? const Icon(Icons.person, size: 60, color: Colors.blue) : null,
              ),
            ),
            const SizedBox(height: 20),
            _buildTextField(_nameController, 'Name'),
            const SizedBox(height: 20),
            _buildTextField(_phoneController, 'Phone No'),
            const SizedBox(height: 20),
            _buildTextField(_emailController, 'Email', readOnly: true),
            const SizedBox(height: 20),
            _buildTextField(_addressController, 'Address'),
            const SizedBox(height: 40),
            ElevatedButton(
              onPressed: _updateProfile,
              child: const Text("Save Changes"),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, {bool readOnly = false}) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.3), spreadRadius: 2, blurRadius: 5)],
      ),
      child: TextField(controller: controller, readOnly: readOnly, decoration: InputDecoration(labelText: label, border: InputBorder.none)),
    );
  }
}
