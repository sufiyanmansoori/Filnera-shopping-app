import 'package:material_ui/material_ui.dart';

import '../../data/models/seller_models.dart';
import '../../data/seller_repository.dart';

class SellerProfileScreen extends StatefulWidget {
  const SellerProfileScreen({super.key});

  @override
  State<SellerProfileScreen> createState() => _SellerProfileScreenState();
}

class _SellerProfileScreenState extends State<SellerProfileScreen> {
  final _repository = SellerRepository();
  final _displayName = TextEditingController();
  final _shopName = TextEditingController();
  final _phone = TextEditingController();
  final _description = TextEditingController();
  final _gstNumber = TextEditingController();
  final _returnPolicy = TextEditingController();
  final _pickupAddress = TextEditingController();
  bool _isLoading = true;
  bool _isSaving = false;
  String? _email;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _displayName.dispose();
    _shopName.dispose();
    _phone.dispose();
    _description.dispose();
    _gstNumber.dispose();
    _returnPolicy.dispose();
    _pickupAddress.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final profile = await _repository.getProfile();
      if (profile == null) {
        _error = 'Create your seller profile from Seller Center first.';
      } else {
        _setFields(profile);
      }
    } catch (error) {
      _error = 'Unable to load shop profile: $error';
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _setFields(SellerProfile profile) {
    _displayName.text = profile.displayName;
    _shopName.text = profile.shopName;
    _phone.text = profile.phone;
    _description.text = profile.description;
    _gstNumber.text = profile.gstNumber;
    _returnPolicy.text = profile.returnPolicy;
    _pickupAddress.text = profile.pickupAddress;
    _email = profile.email;
  }

  Future<void> _save() async {
    if (_displayName.text.trim().isEmpty ||
        _shopName.text.trim().isEmpty ||
        _phone.text.trim().length < 7) {
      setState(
        () => _error = 'Enter a contact name, shop name, and valid phone.',
      );
      return;
    }
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      await _repository.updateProfile(
        displayName: _displayName.text.trim(),
        shopName: _shopName.text.trim(),
        phone: _phone.text.trim(),
        description: _description.text.trim(),
        gstNumber: _gstNumber.text.trim(),
        returnPolicy: _returnPolicy.text.trim(),
        pickupAddress: _pickupAddress.text.trim(),
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Shop profile updated.')));
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Profile could not be saved: $error');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Shop profile')),
    body: _isLoading
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              _field(_displayName, 'Contact name'),
              _field(_shopName, 'Shop name'),
              _field(
                _phone,
                'Contact phone',
                keyboardType: TextInputType.phone,
              ),
              if (_email != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Account email'),
                  subtitle: Text(_email!),
                ),
              _field(_description, 'Shop description', maxLines: 4),
              _field(_gstNumber, 'GST number (optional)'),
              _field(_returnPolicy, 'Return policy', maxLines: 4),
              _field(_pickupAddress, 'Pickup address', maxLines: 3),
              const SizedBox(height: 16),
              const Text(
                'Bank details and payouts are not available until secure payout processing is enabled.',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _isSaving || _email == null ? null : _save,
                child: Text(_isSaving ? 'Saving...' : 'Save shop profile'),
              ),
            ],
          ),
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboardType,
    int maxLines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );
}
