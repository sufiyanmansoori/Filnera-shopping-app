import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/models/seller_models.dart';
import '../../data/seller_repository.dart';

class AddEditProductScreen extends StatefulWidget {
  const AddEditProductScreen({super.key, this.product});

  final SellerProduct? product;

  @override
  State<AddEditProductScreen> createState() => _AddEditProductScreenState();
}

class _AddEditProductScreenState extends State<AddEditProductScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _category = TextEditingController();
  final _price = TextEditingController();
  final _comparePrice = TextEditingController();
  final _stock = TextEditingController();
  final _description = TextEditingController();
  final _imageUrl = TextEditingController();
  final _picker = ImagePicker();
  final _repository = SellerRepository();
  bool _isSaving = false;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    if (product != null) {
      _name.text = product.name;
      _category.text = product.category;
      _price.text = product.price.toString();
      _comparePrice.text = product.compareAtPrice.toString();
      _stock.text = product.stock.toString();
      _description.text = product.description;
      _imageUrl.text = product.imageUrl;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _category.dispose();
    _price.dispose();
    _comparePrice.dispose();
    _stock.dispose();
    _description.dispose();
    _imageUrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1800,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    setState(() => _isUploading = true);
    try {
      _imageUrl.text = await _repository.uploadProductImage(picked);
    } catch (error) {
      if (mounted) {
        final message =
            error.toString().toLowerCase().contains('bucket not found')
            ? "Image storage isn't set up. Run "
                  "supabase/migrations/202612180001_seller_product_images.sql "
                  'in the Supabase SQL Editor, then try again. You can also '
                  'paste an HTTPS image URL below.'
            : 'Image upload failed: $error';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _isSaving || _isUploading) return;
    setState(() => _isSaving = true);
    try {
      final product = SellerProduct(
        id: widget.product?.id ?? '',
        name: _name.text.trim(),
        description: _description.text.trim(),
        category: _category.text.trim(),
        imageUrl: _imageUrl.text.trim(),
        price: double.parse(_price.text.trim()),
        compareAtPrice: _comparePrice.text.trim().isEmpty
            ? double.parse(_price.text.trim())
            : double.parse(_comparePrice.text.trim()),
        stock: int.parse(_stock.text.trim()),
        isActive: true,
      );
      if (widget.product == null) {
        await _repository.createProduct(product.toJson());
      } else {
        await _repository.updateProduct(widget.product!.id, product.toJson());
      }
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Product could not be saved: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.product == null ? 'Add product' : 'Edit product'),
    ),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          OutlinedButton.icon(
            onPressed: _isUploading ? null : _pickImage,
            icon: _isUploading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.add_photo_alternate_outlined),
            label: Text(
              _isUploading ? 'Uploading image...' : 'Choose product image',
            ),
          ),
          if (_imageUrl.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Image.network(
                _imageUrl.text,
                height: 180,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) =>
                    const Text('Image preview unavailable'),
              ),
            ),
          _field(_imageUrl, 'Image URL (optional)', required: false),
          _field(_name, 'Product name'),
          _field(_category, 'Category'),
          _field(
            _price,
            'Price',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            numeric: true,
          ),
          _field(
            _comparePrice,
            'Compare-at price (optional)',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            required: false,
            numeric: true,
          ),
          _field(
            _stock,
            'Stock quantity',
            keyboardType: TextInputType.number,
            integer: true,
          ),
          _field(_description, 'Description', maxLines: 4, required: false),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _isSaving || _isUploading ? null : _save,
            child: Text(_isSaving ? 'Saving...' : 'Save product'),
          ),
        ],
      ),
    ),
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboardType,
    int maxLines = 1,
    bool required = true,
    bool numeric = false,
    bool integer = false,
  }) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: (value) {
        final text = value?.trim() ?? '';
        if (required && text.isEmpty) return 'Required';
        if (numeric && text.isNotEmpty && double.tryParse(text) == null) {
          return 'Enter a valid amount';
        }
        if (integer && (int.tryParse(text) == null || int.parse(text) < 0)) {
          return 'Enter a non-negative whole number';
        }
        return null;
      },
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );
}
